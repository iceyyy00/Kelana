import dotenv from 'dotenv';
dotenv.config();

export const config = {
  port: parseInt(process.env.PORT || '5000', 10),
  nodeEnv: process.env.NODE_ENV || 'development',
  get geminiApiKey() {
    return process.env.GEMINI_API_KEY || '';
  },
  get osrmBaseUrl() {
    return process.env.OSRM_BASE_URL || 'https://router.project-osrm.org';
  },
  get mockMode() {
    return (process.env.MOCK_MODE || 'auto').toLowerCase();
  },
};

export function isGeminiAvailable() {
  return Boolean(config.geminiApiKey && config.geminiApiKey.trim() !== '');
}
