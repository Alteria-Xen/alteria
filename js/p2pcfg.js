// Settings shared by every peer-to-peer connection (online rooms, phone controllers).
// Free public PeerJS broker for finding each other; several STUN servers plus PeerJS's
// free TURN relay so phones on mobile data or strict Wi-Fi can still connect.
'use strict';
window.P2P_PREFIX = 'alteria-game-';
window.P2P_OPTS = (() => {
  const o = {
    debug: 0,
    config: {
      iceServers: [
        { urls: ['stun:stun.l.google.com:19302', 'stun:stun1.l.google.com:19302', 'stun:stun2.l.google.com:19302'] },
        { urls: 'stun:stun.cloudflare.com:3478' },
        { urls: ['turn:eu-0.turn.peerjs.com:3478', 'turn:us-0.turn.peerjs.com:3478'], username: 'peerjs', credential: 'peerjsp' },
      ],
      sdpSemantics: 'unified-plan',
    },
  };
  // ?peer=host:port points at a self-hosted PeerJS server (used for testing).
  const h = new URLSearchParams(location.search).get('peer');
  if (h) { const [host, port] = h.split(':'); Object.assign(o, { host, port: +(port || 443), secure: location.protocol === 'https:' && !/^(localhost|127\.)/.test(host), path: '/' }); }
  return o;
})();
