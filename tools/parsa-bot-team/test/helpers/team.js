import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { TelegramApi } from '../../src/telegram.js';
import { loadTeam } from '../../src/config.js';
import { Store } from '../../src/store.js';
import { TeamService } from '../../src/team.js';

export function tempDir(prefix = 'parsa-bot-team-') {
  return fs.mkdtempSync(path.join(os.tmpdir(), prefix));
}

export function writeTeamConfig(dir, bots, extra = {}) {
  const file = path.join(dir, 'bots.json');
  fs.writeFileSync(file, JSON.stringify({ bots, ...extra }, null, 2));
  return file;
}

export function buildRig({ dir, bots, extra = {}, env = {} }) {
  const file = writeTeamConfig(dir, bots, extra);
  const team = loadTeam({ file, env, autoCreate: false });
  const store = new Store({ file: path.join(dir, 'state.json') });
  let service;
  const apiFactory = (token) => new TelegramApi(token, { base: env.TELEGRAM_API_BASE, timeoutMs: 5000 });
  service = new TeamService({ team, store, apiFactory });
  return { team, store, service, file };
}

export const TWO_BOTS = [
  {
    id: 'graphics',
    title: 'قلم',
    role: 'گرافیک',
    emoji: '🎨',
    tokenEnv: 'BOT_GRAPHICS_TOKEN',
    aliases: ['design', 'graphics', 'گرافیک'],
  },
  {
    id: 'animation',
    title: 'حرکت',
    role: 'انیمیشن',
    emoji: '🎞',
    tokenEnv: 'BOT_ANIMATION_TOKEN',
    aliases: ['anim', 'انیمیشن'],
  },
  {
    id: 'developer',
    title: 'کدزن',
    role: 'برنامه‌نویس',
    emoji: '💻',
    tokenEnv: 'BOT_DEVELOPER_TOKEN',
    aliases: ['dev', 'code'],
  },
];
