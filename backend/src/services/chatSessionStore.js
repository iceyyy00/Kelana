import { getApps } from 'firebase-admin/app';
import { getFirestore, FieldValue } from 'firebase-admin/firestore';

const localSessions = new Map();

function sessionKey(uid, id) {
  return `${uid}/${id}`;
}

function getSessions(uid) {
  if (getApps().length === 0) return null;
  return getFirestore().collection('users').doc(uid).collection('chatSessions');
}

function serialise(value) {
  if (value?.toDate) return value.toDate().toISOString();
  if (value instanceof Date) return value.toISOString();
  if (typeof value === 'string') return value;
  return value ?? null;
}

export function serialiseSession(data) {
  return {
    ...data,
    createdAt: serialise(data.createdAt),
    updatedAt: serialise(data.updatedAt),
    closedAt: serialise(data.closedAt),
  };
}

export async function createChatSession(uid, session) {
  const collection = getSessions(uid);
  if (!collection) {
    const existing = localSessions.get(sessionKey(uid, session.id));
    if (existing) return existing;
    const now = new Date().toISOString();
    const record = {
      id: session.id,
      userId: uid,
      title: session.title,
      lastMessage: '',
      status: 'active',
      createdAt: now,
      updatedAt: now,
      closedAt: null,
      lastIntent: null,
    };
    localSessions.set(sessionKey(uid, session.id), record);
    localSessions.set(`${sessionKey(uid, session.id)}/messages`, []);
    return record;
  }

  const reference = collection.doc(session.id);
  const existing = await reference.get();
  if (existing.exists) return serialiseSession(existing.data());
  await reference.set({
    id: session.id,
    title: session.title,
    lastMessage: '',
    status: 'active',
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
    closedAt: null,
    lastIntent: null,
  });
  const snapshot = await reference.get();
  return serialiseSession(snapshot.data());
}

export async function getChatSession(uid, id) {
  const collection = getSessions(uid);
  if (!collection) {
    return localSessions.get(sessionKey(uid, id)) ?? null;
  }
  const snapshot = await collection.doc(id).get();
  return snapshot.exists ? serialiseSession(snapshot.data()) : null;
}

export async function listChatSessions(uid, limit, cursor) {
  const collection = getSessions(uid);
  if (!collection) {
    let sessions = Array.from(localSessions.values())
      .filter((value) => value?.id && value?.userId === uid)
      .sort((a, b) => String(b.updatedAt).localeCompare(String(a.updatedAt)));
    if (cursor) {
      const cursorIndex = sessions.findIndex((session) => session.id === cursor);
      if (cursorIndex >= 0) sessions = sessions.slice(cursorIndex + 1);
    }
    const page = sessions.slice(0, limit);
    return {
      data: page,
      nextCursor: page.length === limit && sessions.length > limit ? page.at(-1).id : null,
    };
  }

  let query = collection.orderBy('updatedAt', 'desc').limit(limit);
  if (cursor) {
    const cursorSnapshot = await collection.doc(cursor).get();
    if (cursorSnapshot.exists) query = query.startAfter(cursorSnapshot);
  }
  const snapshot = await query.get();
  const data = snapshot.docs.map((doc) => serialiseSession(doc.data()));
  return {
    data,
    nextCursor: snapshot.docs.length === limit ? snapshot.docs.at(-1).id : null,
  };
}

export async function appendChatMessage(uid, sessionId, message) {
  const collection = getSessions(uid);
  if (!collection) {
    const session = localSessions.get(sessionKey(uid, sessionId));
    if (!session) return null;
    const messages = localSessions.get(`${sessionKey(uid, sessionId)}/messages`) || [];
    const existing = messages.find((item) => item.id === message.id);
    if (existing) return existing;
    const record = {
      id: message.id,
      role: message.role,
      text: message.text,
      createdAt: new Date().toISOString(),
      sequence: message.sequence,
      order: message.sequence,
    };
    messages.push(record);
    localSessions.set(`${sessionKey(uid, sessionId)}/messages`, messages);
    session.lastMessage = message.text;
    session.updatedAt = record.createdAt;
    session.status = 'active';
    session.closedAt = null;
    if (message.title) session.title = message.title;
    if (message.parsedIntent) session.lastIntent = message.parsedIntent;
    return record;
  }

  const sessionRef = collection.doc(sessionId);
  const sessionSnapshot = await sessionRef.get();
  if (!sessionSnapshot.exists) return null;

  const messageRef = sessionRef.collection('messages').doc(message.id);
  const existing = await messageRef.get();
  if (existing.exists) return serialiseSession(existing.data());

  const now = FieldValue.serverTimestamp();
  const batch = getFirestore().batch();
  batch.set(messageRef, {
    id: message.id,
    role: message.role,
    text: message.text,
    createdAt: now,
    sequence: message.sequence,
    order: message.sequence,
  });
  batch.set(sessionRef, {
    lastMessage: message.text,
    updatedAt: now,
    status: 'active',
    closedAt: null,
    ...(message.title ? { title: message.title } : {}),
    ...(message.parsedIntent ? { lastIntent: message.parsedIntent } : {}),
  }, { merge: true });
  await batch.commit();
  const saved = await messageRef.get();
  return serialiseSession(saved.data());
}

export async function updateChatSessionIntent(uid, sessionId, intent) {
  const collection = getSessions(uid);
  if (!collection) {
    const session = localSessions.get(sessionKey(uid, sessionId));
    if (!session) return null;
    session.lastIntent = intent;
    return session;
  }

  const reference = collection.doc(sessionId);
  const snapshot = await reference.get();
  if (!snapshot.exists) return null;
  await reference.set({ lastIntent: intent }, { merge: true });
  const updated = await reference.get();
  return serialiseSession(updated.data());
}

export async function listChatMessages(uid, sessionId, limit, cursor) {
  const collection = getSessions(uid);
  if (!collection) {
    const session = localSessions.get(sessionKey(uid, sessionId));
    if (!session) return null;
    let messages = (localSessions.get(`${sessionKey(uid, sessionId)}/messages`) || [])
      .sort((a, b) => a.sequence - b.sequence);
    if (cursor) {
      const cursorIndex = messages.findIndex((message) => message.id === cursor);
      if (cursorIndex >= 0) messages = messages.slice(cursorIndex + 1);
    }
    const page = messages.slice(0, limit);
    return { data: page, nextCursor: page.length === limit && messages.length > limit ? page.at(-1).id : null };
  }

  const sessionRef = collection.doc(sessionId);
  if (!(await sessionRef.get()).exists) return null;
  let query = sessionRef.collection('messages').orderBy('sequence').limit(limit);
  if (cursor) {
    const cursorSnapshot = await sessionRef.collection('messages').doc(cursor).get();
    if (cursorSnapshot.exists) query = query.startAfter(cursorSnapshot);
  }
  const snapshot = await query.get();
  const data = snapshot.docs.map((doc) => serialiseSession(doc.data()));
  return { data, nextCursor: snapshot.docs.length === limit ? snapshot.docs.at(-1).id : null };
}

export async function setChatSessionStatus(uid, id, status) {
  const collection = getSessions(uid);
  if (!collection) {
    const session = localSessions.get(sessionKey(uid, id));
    if (!session) return null;
    session.status = status;
    session.updatedAt = new Date().toISOString();
    session.closedAt = status === 'closed' ? session.updatedAt : null;
    return session;
  }

  const reference = collection.doc(id);
  const snapshot = await reference.get();
  if (!snapshot.exists) return null;
  await reference.set({
    status,
    updatedAt: FieldValue.serverTimestamp(),
    closedAt: status === 'closed' ? FieldValue.serverTimestamp() : null,
  }, { merge: true });
  const updated = await reference.get();
  return serialiseSession(updated.data());
}

export async function deleteChatSession(uid, id) {
  const collection = getSessions(uid);
  if (!collection) {
    if (!localSessions.has(sessionKey(uid, id))) return false;
    localSessions.delete(sessionKey(uid, id));
    localSessions.delete(`${sessionKey(uid, id)}/messages`);
    return true;
  }

  const reference = collection.doc(id);
  const snapshot = await reference.get();
  if (!snapshot.exists) return false;
  await getFirestore().recursiveDelete(reference);
  return true;
}
