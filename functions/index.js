const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const admin = require('firebase-admin');

admin.initializeApp();

/**
 * Sends a push notification to the recipient's FCM token whenever a new
 * document is created in `notifications/{notificationId}`.
 */
exports.sendMatchNotificationPush = onDocumentCreated(
  'notifications/{notificationId}',
  async (event) => {
    const data = event.data?.data();
    if (!data) return;

    const recipientId = data.recipientId;
    if (!recipientId) return;

    const userDoc = await admin
      .firestore()
      .collection('users')
      .doc(recipientId)
      .get();

    const userData = userDoc.data();
    if (userData?.pushEnabled === false) return;

    const fcmToken = userData?.fcmToken;
    if (!fcmToken) return;

    const senderName = data.senderName || 'Someone';
    const action = data.action || 'updated';
    const target = data.target || '';

    await admin.messaging().send({
      token: fcmToken,
      notification: {
        title: 'SportMatch',
        body: `${senderName} ${action} ${target}`.trim(),
      },
      data: {
        matchId: data.matchId || '',
        type: data.type || 'general',
      },
      android: {
        priority: 'high',
        notification: {
          channelId: 'sportmatch_alerts',
        },
      },
      apns: {
        payload: {
          aps: {
            sound: 'default',
          },
        },
      },
    });
  }
);

/**
 * Sends a push notification to joined match participants when a new chat
 * message is posted in `matches/{matchId}/messages/{messageId}`.
 */
exports.sendMatchChatPush = onDocumentCreated(
  'matches/{matchId}/messages/{messageId}',
  async (event) => {
    const message = event.data?.data();
    if (!message) return;

    // Host Q&A questions create a notification doc handled by sendMatchNotificationPush.
    if (message.isQuestion === true) return;

    const matchId = event.params.matchId;
    const senderId = message.senderId;
    const senderName = message.senderName || 'Player';
    const text = message.text || '';

    const matchDoc = await admin
      .firestore()
      .collection('matches')
      .doc(matchId)
      .get();
    if (!matchDoc.exists) return;

    const matchData = matchDoc.data();
    const recipients = (matchData.joinedUserIds || []).filter(
      (uid) => uid !== senderId
    );
    if (recipients.length === 0) return;

    const userDocs = await Promise.all(
      recipients.map((uid) =>
        admin.firestore().collection('users').doc(uid).get()
      )
    );

    const tokens = userDocs
      .filter((doc) => {
        const data = doc.data();
        if (!data || data.pushEnabled === false) return false;
        const blocked = Array.isArray(data.blockedUserIds)
          ? data.blockedUserIds
          : [];
        return !blocked.includes(senderId);
      })
      .map((doc) => doc.data()?.fcmToken)
      .filter((t) => typeof t === 'string' && t.length > 0);

    if (tokens.length === 0) return;

    await admin.messaging().sendEachForMulticast({
      tokens,
      notification: {
        title: `${matchData.title || 'Match Chat'}`,
        body: `${senderName}: ${text}`,
      },
      data: {
        matchId,
        type: 'chat',
      },
      android: {
        priority: 'high',
        notification: {
          channelId: 'sportmatch_alerts',
        },
      },
      apns: {
        payload: {
          aps: {
            sound: 'default',
          },
        },
      },
    });
  }
);
