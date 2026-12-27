package com.expose.air

import android.content.Context
import com.google.firebase.firestore.FirebaseFirestore
import com.google.firebase.firestore.ListenerRegistration
import kotlinx.coroutines.tasks.await
import org.webrtc.AudioSource
import org.webrtc.AudioTrack
import org.webrtc.DataChannel
import org.webrtc.IceCandidate
import org.webrtc.MediaConstraints
import org.webrtc.PeerConnection
import org.webrtc.PeerConnectionFactory
import org.webrtc.RtpReceiver
import org.webrtc.SdpObserver
import org.webrtc.SessionDescription
import org.webrtc.PeerConnection.Observer
import org.webrtc.PeerConnection.IceConnectionState
import org.webrtc.PeerConnection.IceGatheringState
import org.webrtc.PeerConnection.SignalingState
import org.webrtc.MediaStream
import org.webrtc.PeerConnectionFactory.InitializationOptions

/**
 * One-to-one voice calling using WebRTC media and Firestore signaling.
 * Signaling documents contain only the two participant UIDs.
 */
class AirVoiceCall(
    context: Context,
    private val db: FirebaseFirestore,
    private val myUid: String,
    private val callId: String,
    private val onState: (String) -> Unit
) {
    companion object {
        @Volatile private var initialized = false
        @Synchronized private fun initialize(context: Context) {
            if (!initialized) {
                PeerConnectionFactory.initialize(
                    InitializationOptions.builder(context.applicationContext).createInitializationOptions()
                )
                initialized = true
            }
        }
    }

    private val factory: PeerConnectionFactory
    private var peer: PeerConnection? = null
    private var audioSource: AudioSource? = null
    private var audioTrack: AudioTrack? = null
    private var callListener: ListenerRegistration? = null
    private var candidateListener: ListenerRegistration? = null
    private var remoteDescriptionSet = false
    private val queuedCandidates = mutableListOf<IceCandidate>()
    private var closed = false

    init {
        initialize(context)
        factory = PeerConnectionFactory.builder().createPeerConnectionFactory()
    }

    private fun createPeer(remoteCandidateCollection: String) {
        if (peer != null) return
        val iceServers = listOf(
            PeerConnection.IceServer.builder("stun:stun.l.google.com:19302").createIceServer(),
            PeerConnection.IceServer.builder("stun:stun1.l.google.com:19302").createIceServer()
        )
        peer = factory.createPeerConnection(iceServers, object : Observer {
            override fun onSignalingChange(state: SignalingState?) = Unit
            override fun onIceConnectionChange(state: IceConnectionState?) {
                when (state) {
                    IceConnectionState.CONNECTED, IceConnectionState.COMPLETED -> onState("Connected")
                    IceConnectionState.DISCONNECTED -> onState("Reconnecting…")
                    IceConnectionState.FAILED -> onState("Connection failed. Network/TURN may be required.")
                    IceConnectionState.CLOSED -> onState("Call ended")
                    else -> Unit
                }
            }
            override fun onIceConnectionReceivingChange(receiving: Boolean) = Unit
            override fun onIceGatheringChange(state: IceGatheringState?) = Unit
            override fun onIceCandidate(candidate: IceCandidate?) {
                if (candidate == null || closed) return
                val data = mapOf(
                    "candidate" to candidate.sdp,
                    "sdpMid" to (candidate.sdpMid ?: "0"),
                    "sdpMLineIndex" to candidate.sdpMLineIndex,
                    "fromUid" to myUid
                )
                db.collection("calls").document(callId)
                    .collection(if (remoteCandidateCollection == "callerCandidates") "calleeCandidates" else "callerCandidates")
                    .add(data)
            }
            override fun onIceCandidatesRemoved(candidates: Array<out IceCandidate>?) = Unit
            override fun onAddStream(stream: MediaStream?) = Unit
            override fun onRemoveStream(stream: MediaStream?) = Unit
            override fun onDataChannel(channel: DataChannel?) = Unit
            override fun onRenegotiationNeeded() = Unit
            override fun onAddTrack(receiver: RtpReceiver?, streams: Array<out MediaStream>?) = Unit
        }) ?: throw IllegalStateException("Could not create WebRTC connection")

        audioSource = factory.createAudioSource(MediaConstraints())
        audioTrack = factory.createAudioTrack("expose_air_audio", audioSource)
        peer?.addTrack(audioTrack, listOf("expose_air_stream"))
        listenForCandidates(remoteCandidateCollection)
    }

    private fun listenForCandidates(collection: String) {
        candidateListener?.remove()
        candidateListener = db.collection("calls").document(callId).collection(collection)
            .addSnapshotListener { snapshot, error ->
                if (error != null || snapshot == null || closed) return@addSnapshotListener
                snapshot.documentChanges.forEach { change ->
                    val doc = change.document
                    val candidate = IceCandidate(
                        doc.getString("sdpMid") ?: "0",
                        (doc.getLong("sdpMLineIndex") ?: 0L).toInt(),
                        doc.getString("candidate") ?: return@forEach
                    )
                    if (remoteDescriptionSet) peer?.addIceCandidate(candidate)
                    else queuedCandidates.add(candidate)
                }
            }
    }

    private fun applyQueuedCandidates() {
        remoteDescriptionSet = true
        queuedCandidates.forEach { peer?.addIceCandidate(it) }
        queuedCandidates.clear()
    }

    suspend fun startOutgoing(calleeId: String, callerName: String): String {
        require(calleeId.isNotBlank() && calleeId != myUid) { "Invalid contact." }
        createPeer("calleeCandidates")
        val callRef = db.collection("calls").document(callId)
        callRef.set(
            mapOf(
                "callerId" to myUid,
                "callerName" to callerName,
                "calleeId" to calleeId,
                "status" to "ringing",
                "callType" to "voice",
                "createdAt" to System.currentTimeMillis()
            )
        ).await()
        callListener = callRef.addSnapshotListener { snapshot, error ->
            if (error != null || snapshot == null || closed) return@addSnapshotListener
            when (snapshot.getString("status")) {
                "rejected" -> { onState("Call rejected"); closePeer() }
                "ended" -> { onState("Call ended"); closePeer() }
                else -> {
                    val answer = snapshot.getString("answerSdp")
                    if (!answer.isNullOrBlank() && !remoteDescriptionSet) {
                        peer?.setRemoteDescription(object : SdpObserver {
                            override fun onSetSuccess() { applyQueuedCandidates(); onState("Connecting…") }
                            override fun onSetFailure(error: String?) { onState("Answer error: $error") }
                            override fun onCreateSuccess(desc: SessionDescription?) = Unit
                            override fun onCreateFailure(error: String?) = Unit
                        }, SessionDescription(SessionDescription.Type.ANSWER, answer))
                    }
                }
            }
        }
        val constraints = MediaConstraints()
        peer?.createOffer(object : SdpObserver {
            override fun onCreateSuccess(desc: SessionDescription?) {
                if (desc == null) { onState("Could not create call offer"); return }
                peer?.setLocalDescription(object : SdpObserver {
                    override fun onSetSuccess() {
                        callRef.update("offerSdp", desc.description)
                            .addOnSuccessListener { onState("Calling…") }
                            .addOnFailureListener { onState("Could not send call request") }
                    }
                    override fun onSetFailure(error: String?) { onState("Call setup failed: $error") }
                    override fun onCreateSuccess(value: SessionDescription?) = Unit
                    override fun onCreateFailure(error: String?) = Unit
                }, desc)
            }
            override fun onSetSuccess() = Unit
            override fun onCreateFailure(error: String?) { onState("Call offer failed: $error") }
            override fun onSetFailure(error: String?) = Unit
        }, constraints)
        return callId
    }

    suspend fun acceptIncoming() {
        val callRef = db.collection("calls").document(callId)
        val data = callRef.get().await()
        require(data.getString("calleeId") == myUid && data.getString("status") == "ringing") {
            "This call is no longer available."
        }
        val offer = data.getString("offerSdp") ?: error("Call offer is missing.")
        createPeer("callerCandidates")
        peer?.setRemoteDescription(object : SdpObserver {
            override fun onSetSuccess() {
                applyQueuedCandidates()
                peer?.createAnswer(object : SdpObserver {
                    override fun onCreateSuccess(desc: SessionDescription?) {
                        if (desc == null) { onState("Could not answer call"); return }
                        peer?.setLocalDescription(object : SdpObserver {
                            override fun onSetSuccess() {
                                callRef.update(
                                    mapOf("answerSdp" to desc.description, "status" to "connected", "answeredAt" to System.currentTimeMillis())
                                ).addOnSuccessListener { onState("Connecting…") }
                                    .addOnFailureListener { onState("Could not send answer") }
                            }
                            override fun onSetFailure(error: String?) { onState("Answer setup failed: $error") }
                            override fun onCreateSuccess(value: SessionDescription?) = Unit
                            override fun onCreateFailure(error: String?) = Unit
                        }, desc)
                    }
                    override fun onSetSuccess() = Unit
                    override fun onCreateFailure(error: String?) { onState("Could not create answer: $error") }
                    override fun onSetFailure(error: String?) = Unit
                }, MediaConstraints())
            }
            override fun onSetFailure(error: String?) { onState("Incoming call setup failed: $error") }
            override fun onCreateSuccess(value: SessionDescription?) = Unit
            override fun onCreateFailure(error: String?) = Unit
        }, SessionDescription(SessionDescription.Type.OFFER, offer))
        callListener = callRef.addSnapshotListener { snapshot, error ->
            if (error == null && snapshot?.getString("status") == "ended" && !closed) {
                onState("Caller ended the call")
                closePeer()
            }
        }
    }

    suspend fun rejectIncoming() {
        db.collection("calls").document(callId).update("status", "rejected").await()
        onState("Call rejected")
        closePeer()
    }

    suspend fun hangup() {
        try { db.collection("calls").document(callId).update("status", "ended", "endedAt", System.currentTimeMillis()).await() }
        finally { onState("Call ended"); closePeer() }
    }

    fun closePeer() {
        if (closed) return
        closed = true
        callListener?.remove()
        candidateListener?.remove()
        peer?.close()
        peer?.dispose()
        peer = null
        audioTrack?.dispose()
        audioSource?.dispose()
        audioTrack = null
        audioSource = null
        factory.dispose()
    }
}
