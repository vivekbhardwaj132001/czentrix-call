// CZ Connect signalling server: logs users in with Firebase, relays WebRTC messages, sends call notifications.
require('dotenv').config();
const express = require('express');
const http = require('http');
const { Server } = require('socket.io');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');

initializeApp(); // uses the key file named in GOOGLE_APPLICATION_CREDENTIALS

const app = express();
app.get('/', (req, res) => res.send('CZ Connect server is running'));

const server = http.createServer(app);
const io = new Server(server);

// Every socket must send a valid Firebase ID token, otherwise it is rejected.
io.use(async (socket, next) => {
  try {
    const user = await getAuth().verifyIdToken(socket.handshake.auth.token);
    socket.uid = user.uid;
    socket.name = user.name || 'Someone';
    next();
  } catch (e) {
    next(new Error('unauthorized'));
  }
});

io.on('connection', (socket) => {
  socket.join(socket.uid); // a room per user, so we can reach them by uid

  // These events are only passed from one user to the other.
  for (const event of ['call', 'accept', 'reject', 'end', 'offer', 'answer', 'ice', 'video']) {
    socket.on(event, (data) => {
      if (typeof data?.to !== 'string') return; // ignore bad messages
      io.to(data.to).emit(event, { ...data, from: socket.uid, name: socket.name });
    });
  }

  // A new call also sends a push notification, so a user whose app is closed still sees it.
  socket.on('call', (data) => typeof data?.to === 'string' && sendCallNotification(socket, data).catch(console.error));
});

async function sendCallNotification(socket, { to, video }) {
  const doc = await getFirestore().collection('tokens').doc(to).get();
  const token = doc.get('token');
  if (!token) return;
  await getMessaging().send({
    token,
    notification: { title: `Incoming ${video ? 'video' : 'voice'} call`, body: `${socket.name} is calling you` },
    data: { callerId: socket.uid, name: socket.name, video: String(!!video) }, // 'from' is reserved by FCM
    android: { priority: 'high' },
    apns: { payload: { aps: { sound: 'default' } } },
  });
}

const PORT = process.env.PORT || 3000;
server.listen(PORT, () => console.log(`Server listening on ${PORT}`));
