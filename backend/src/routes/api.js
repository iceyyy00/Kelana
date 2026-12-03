import express from 'express';
import { randomBytes } from 'node:crypto';
import { parseUserIntent } from '../services/geminiService.js';
import { buildManualItinerary } from '../services/manualItineraryService.js';
import { searchPlaces } from '../services/placesService.js';
import { config, isGeminiAvailable } from '../config/env.js';
import { requireAuth } from '../middleware/requireAuth.js';
import {
  deleteItinerary,
  findItineraryByShareCode,
  getItinerary,
  listItineraries,
  saveItinerary,
} from '../services/itineraryStore.js';
import {
  appendChatMessage,
  createChatSession,
  deleteChatSession,
  getChatSession,
  listChatMessages,
  listChatSessions,
  setChatSessionStatus,
  updateChatSessionIntent,
} from '../services/chatSessionStore.js';

const router = express.Router();

const ID_PATTERN = /^[A-Za-z0-9_-]{1,128}$/;

function validHistory(history) {
  return Array.isArray(history) &&
    history.length <= 20 &&
    history.every((message) =>
      message &&
      ['user', 'model'].includes(message.role) &&
      Array.isArray(message.parts) &&
      message.parts.length === 1 &&
      typeof message.parts[0]?.text === 'string' &&
      message.parts[0].text.length > 0 &&
      message.parts[0].text.length <= 2000
    );
}

/**
 * Health check & environment status
 */
router.get('/health', (req, res) => {
  res.json({
    status: 'ok',
    app: 'Kelana Backend API Proxy',
    version: '1.0.0',
    mode: config.mockMode,
    apiStatus: {
      geminiConfigured: isGeminiAvailable(),
      placeSearchProvider: 'Photon',
      routingProvider: config.mockMode === 'always' ? 'heuristic' : 'OSRM',
      routingConfigured: config.mockMode !== 'always' && Boolean(config.osrmBaseUrl),
    },
    timestamp: new Date().toISOString()
  });
});

/**
 * 1. Parse user chat/query into structured travel intent
 * POST /api/parse-intent
 * Body: { query: string, preferences?: object }
 */
router.post('/parse-intent', requireAuth, async (req, res) => {
  try {
    const { query, preferences, history = [] } = req.body;

    if (!query || typeof query !== 'string' || query.trim().length === 0) {
      return res.status(400).json({
        error: 'Parameter "query" wajib diisi dengan teks permintaan perjalanan.'
      });
    }
    if (!validHistory(history)) {
      return res.status(400).json({
        success: false,
        error: 'Riwayat percakapan tidak valid.',
      });
    }

    console.log('[API /parse-intent] Processing intent request');
    const parsedIntent = await parseUserIntent(
      query.trim(),
      preferences || {},
      history,
    );

    const destination = parsedIntent.location ?? parsedIntent.destination;
    if (
      typeof destination !== 'string' ||
      destination.trim().length === 0 ||
      destination.toLowerCase().includes('belum ditentukan')
    ) {
      return res.status(200).json({
        success: true,
        data: parsedIntent
      });
    }

    return res.json({
      success: true,
      data: parsedIntent
    });
  } catch (error) {
    console.error('[API /parse-intent] Error:', error);
    return res.status(500).json({
      success: false,
      error: 'Gagal memproses niat perjalanan: ' + error.message
    });
  }
});

/**
 * 2. Search places matching intent criteria
 * POST /api/search-places
 * Body: { location: string, categories?: string[], budget?: number }
 */
router.post('/search-places', requireAuth, async (req, res) => {
  try {
    const intent = req.body || {};
    if (typeof intent.location !== 'string' || intent.location.trim().length === 0) {
      return res.status(400).json({
        success: false,
        error: 'Destination is required before searching for places.',
      });
    }
    intent.location = intent.location.trim();

    console.log(`[API /search-places] Searching places for ${intent.location}`);
    const places = await searchPlaces(intent);

    return res.json({
      success: true,
      count: places.length,
      data: places
    });
  } catch (error) {
    console.error('[API /search-places] Error:', error);
    return res.status(500).json({
      success: false,
      error: 'Gagal mencari tempat: ' + error.message
    });
  }
});

/**
 * 3. Build a scheduled itinerary from selected places
 * POST /api/build-itinerary
 * Body: { places: Place[], intent?: ParsedIntent }
 */
router.post('/build-itinerary', requireAuth, async (req, res) => {
  try {
    const { places, intent } = req.body;

    if (!places || !Array.isArray(places) || places.length === 0) {
      return res.status(400).json({
        error: 'Parameter "places" harus berupa array tempat (minimal 1 tempat).'
      });
    }
    if (!intent || typeof intent.location !== 'string' || !intent.location.trim()) {
      return res.status(400).json({
        success: false,
        error: 'Kota atau destinasi diperlukan untuk menyusun itinerary.',
      });
    }

    console.log(`[API /build-itinerary] Building itinerary for ${places.length} places`);

    const manualItinerary = await buildManualItinerary(places, intent);
    if (manualItinerary.places.length === 0 && Number(intent.budget) > 0) {
      return res.status(422).json({
        success: false,
        error: manualItinerary.summary,
      });
    }

    const itineraryResult = {
      id: 'itinerary_' + Date.now(),
      title: manualItinerary.title,
      summary: manualItinerary.summary,
      rawQuery: intent.userNotes || '',
      location: intent.location,
      totalEstimatedTravelMinutes: manualItinerary.totalEstimatedTravelMinutes,
      travelLegs: manualItinerary.travelLegs,
      polylinePoints: manualItinerary.polylinePoints,
      routeStatus: manualItinerary.routeStatus,
      places: manualItinerary.places,
      createdAt: new Date().toISOString(),
      status: 'draft'
    };

    return res.json({
      success: true,
      data: itineraryResult
    });
  } catch (error) {
    console.error('[API /build-itinerary] Error:', error);
    return res.status(500).json({
      success: false,
      error: 'Gagal menyusun itinerary: ' + error.message
    });
  }
});

/**
 * 4. Chat sessions
 */
router.post('/chat-sessions', requireAuth, async (req, res) => {
  try {
    const body = req.body || {};
    const id = String(body.id || 'chat_' + Date.now() + '_' + randomBytes(6).toString('hex'));
    if (!ID_PATTERN.test(id)) {
      return res.status(400).json({ success: false, error: 'ID sesi tidak valid.' });
    }
    const title = typeof body.title === 'string'
      ? Array.from(body.title.trim()).slice(0, 60).join('')
      : 'Percakapan baru';
    const data = await createChatSession(req.user.uid, { id, title });
    return res.status(201).json({ success: true, data });
  } catch (error) {
    console.error('[API /chat-sessions] Error creating session:', error);
    return res.status(500).json({ success: false, error: 'Gagal membuat sesi chat.' });
  }
});

router.get('/chat-sessions', requireAuth, async (req, res) => {
  try {
    const limit = Math.min(100, Math.max(1, Number.parseInt(req.query.limit, 10) || 20));
    const cursor = typeof req.query.cursor === 'string' ? req.query.cursor : null;
    if (cursor && !ID_PATTERN.test(cursor)) {
      return res.status(400).json({ success: false, error: 'Cursor tidak valid.' });
    }
    const data = await listChatSessions(req.user.uid, limit, cursor);
    return res.json({ success: true, ...data });
  } catch (error) {
    console.error('[API /chat-sessions] Error listing sessions:', error);
    return res.status(500).json({ success: false, error: 'Gagal memuat daftar sesi chat.' });
  }
});

router.post('/chat-sessions/:id/messages', requireAuth, async (req, res) => {
  try {
    if (!ID_PATTERN.test(req.params.id)) {
      return res.status(400).json({ success: false, error: 'ID sesi tidak valid.' });
    }
    const body = req.body || {};
    if (!['user', 'model'].includes(body.role)) {
      return res.status(400).json({ success: false, error: 'Peran pesan tidak valid.' });
    }
    if (typeof body.text !== 'string' || body.text.length < 1 || body.text.length > 2000) {
      return res.status(400).json({ success: false, error: 'Isi pesan harus 1-2000 karakter.' });
    }
    const messageId = String(body.messageId || body.id || '');
    if (!ID_PATTERN.test(messageId)) {
      return res.status(400).json({ success: false, error: 'ID pesan tidak valid.' });
    }
    const sequence = Number.isInteger(body.sequence) && body.sequence >= 0
      ? body.sequence
      : Date.now();
    const title = typeof body.title === 'string'
      ? Array.from(body.title.trim()).slice(0, 60).join('')
      : null;
    const data = await appendChatMessage(req.user.uid, req.params.id, {
      id: messageId,
      role: body.role,
      text: body.text,
      sequence,
      title,
      parsedIntent: body.parsedIntent && typeof body.parsedIntent === 'object'
        ? body.parsedIntent
        : null,
    });
    if (!data) {
      return res.status(404).json({ success: false, error: 'Sesi chat tidak ditemukan.' });
    }
    return res.status(201).json({ success: true, data });
  } catch (error) {
    console.error('[API /chat-sessions/:id/messages] Error appending message:', error);
    return res.status(500).json({ success: false, error: 'Gagal menyimpan pesan chat.' });
  }
});

router.get('/chat-sessions/:id', requireAuth, async (req, res) => {
  try {
    if (!ID_PATTERN.test(req.params.id)) {
      return res.status(400).json({ success: false, error: 'ID sesi tidak valid.' });
    }
    const session = await getChatSession(req.user.uid, req.params.id);
    if (!session) {
      return res.status(404).json({ success: false, error: 'Sesi chat tidak ditemukan.' });
    }
    const limit = Math.min(100, Math.max(1, Number.parseInt(req.query.limit, 10) || 100));
    const cursor = typeof req.query.cursor === 'string' ? req.query.cursor : null;
    if (cursor && !ID_PATTERN.test(cursor)) {
      return res.status(400).json({ success: false, error: 'Cursor tidak valid.' });
    }
    const messages = await listChatMessages(req.user.uid, req.params.id, limit, cursor);
    return res.json({ success: true, data: { session, messages: messages?.data || [], nextCursor: messages?.nextCursor || null } });
  } catch (error) {
    console.error('[API /chat-sessions/:id] Error loading session:', error);
    return res.status(500).json({ success: false, error: 'Gagal memuat sesi chat.' });
  }
});

router.put('/chat-sessions/:id/intent', requireAuth, async (req, res) => {
  try {
    if (!ID_PATTERN.test(req.params.id)) {
      return res.status(400).json({ success: false, error: 'ID sesi tidak valid.' });
    }
    if (!req.body?.intent || typeof req.body.intent !== 'object' || Array.isArray(req.body.intent)) {
      return res.status(400).json({ success: false, error: 'Intent sesi tidak valid.' });
    }
    const data = await updateChatSessionIntent(
      req.user.uid,
      req.params.id,
      req.body.intent,
    );
    if (!data) return res.status(404).json({ success: false, error: 'Sesi chat tidak ditemukan.' });
    return res.json({ success: true, data });
  } catch (error) {
    console.error('[API /chat-sessions/:id/intent] Error updating intent:', error);
    return res.status(500).json({ success: false, error: 'Gagal menyimpan intent sesi chat.' });
  }
});

router.post('/chat-sessions/:id/close', requireAuth, async (req, res) => {
  try {
    if (!ID_PATTERN.test(req.params.id)) {
      return res.status(400).json({ success: false, error: 'ID sesi tidak valid.' });
    }
    const data = await setChatSessionStatus(req.user.uid, req.params.id, 'closed');
    if (!data) return res.status(404).json({ success: false, error: 'Sesi chat tidak ditemukan.' });
    return res.json({ success: true, data });
  } catch (error) {
    return res.status(500).json({ success: false, error: 'Gagal menutup sesi chat.' });
  }
});

router.post('/chat-sessions/:id/resume', requireAuth, async (req, res) => {
  try {
    if (!ID_PATTERN.test(req.params.id)) {
      return res.status(400).json({ success: false, error: 'ID sesi tidak valid.' });
    }
    const data = await setChatSessionStatus(req.user.uid, req.params.id, 'active');
    if (!data) return res.status(404).json({ success: false, error: 'Sesi chat tidak ditemukan.' });
    return res.json({ success: true, data });
  } catch (error) {
    return res.status(500).json({ success: false, error: 'Gagal melanjutkan sesi chat.' });
  }
});

router.delete('/chat-sessions/:id', requireAuth, async (req, res) => {
  try {
    if (!ID_PATTERN.test(req.params.id)) {
      return res.status(400).json({ success: false, error: 'ID sesi tidak valid.' });
    }
    const deleted = await deleteChatSession(req.user.uid, req.params.id);
    return res.json({ success: deleted });
  } catch (error) {
    console.error('[API /chat-sessions/:id] Error deleting session:', error);
    return res.status(500).json({ success: false, error: 'Gagal menghapus sesi chat.' });
  }
});

/**
 * 5. CRUD Itineraries (Proxy / Local Store)
 */
router.get('/itineraries', requireAuth, async (req, res) => {
  try {
    const items = await listItineraries(req.user.uid);
    return res.json({ success: true, data: items });
  } catch (error) {
    console.error('[API /itineraries] Error loading itineraries:', error);
    return res.status(500).json({ success: false, error: 'Gagal memuat itinerary.' });
  }
});

router.post('/itineraries', requireAuth, async (req, res) => {
  try {
    if (!req.body || typeof req.body !== 'object' || Array.isArray(req.body)) {
      return res.status(400).json({ success: false, error: 'Data itinerary tidak valid.' });
    }

    const itinerary = { ...req.body };
    if (itinerary.id != null && !/^[A-Za-z0-9_-]{1,128}$/.test(String(itinerary.id))) {
      return res.status(400).json({ success: false, error: 'ID itinerary tidak valid.' });
    }
    itinerary.id ||= 'itin_' + Date.now();
    itinerary.userId = req.user.uid;
    itinerary.updatedAt = new Date().toISOString();
    const existingItinerary = await getItinerary(req.user.uid, itinerary.id);
    itinerary.shareCode = existingItinerary?.shareCode ??
      'KLN-' + randomBytes(6).toString('hex').toUpperCase();

    await saveItinerary(req.user.uid, itinerary);
    return res.json({ success: true, data: itinerary });
  } catch (error) {
    console.error('[API /itineraries] Error saving itinerary:', error);
    return res.status(500).json({ success: false, error: 'Gagal menyimpan itinerary.' });
  }
});

router.get('/itineraries/:id', requireAuth, async (req, res) => {
  try {
    const item = (await listItineraries(req.user.uid)).find(({ id }) => id === req.params.id);
    if (!item) {
      return res.status(404).json({ success: false, error: 'Itinerary tidak ditemukan.' });
    }
    return res.json({ success: true, data: item });
  } catch (error) {
    console.error('[API /itineraries/:id] Error loading itinerary:', error);
    return res.status(500).json({ success: false, error: 'Gagal memuat itinerary.' });
  }
});

router.delete('/itineraries/:id', requireAuth, async (req, res) => {
  try {
    const deleted = await deleteItinerary(req.user.uid, req.params.id);
    return res.json({ success: deleted });
  } catch (error) {
    console.error('[API /itineraries/:id] Error deleting itinerary:', error);
    return res.status(500).json({ success: false, error: 'Gagal menghapus itinerary.' });
  }
});

router.get('/share/:shareCode', async (req, res) => {
  try {
    const item = await findItineraryByShareCode(req.params.shareCode.toUpperCase());
    if (item) {
      return res.json({ success: true, data: item });
    }
    return res.status(404).json({ error: 'Kode share tidak valid atau sudah kadaluarsa.' });
  } catch (error) {
    console.error('[API /share/:shareCode] Error finding shared itinerary:', error);
    return res.status(500).json({ success: false, error: 'Gagal memuat itinerary bersama.' });
  }
});

export default router;
