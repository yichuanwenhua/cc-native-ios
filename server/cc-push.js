'use strict';
/**
 * CC 推送模块（零依赖，直接 require 即可用）
 * ------------------------------------------------------------
 * 作用：把「有人给你发消息」变成 iPhone 上的系统通知。
 * 用 APNs Token 鉴权（.p8 私钥 + Key ID + Team ID），不需要证书文件。
 *
 * 需要配置的环境变量（或 cc-push.config.json）：
 *   APNS_KEY_FILE   .p8 私钥的绝对路径（AuthKey_XXXX.p8）
 *   APNS_KEY_ID     私钥对应的 Key ID（10 位）
 *   APNS_TEAM_ID    开发者账号的 Team ID（10 位）
 *   APNS_TOPIC      App 的 Bundle ID，例如 cn.yccmhq.cc
 *   APNS_ENV        production | development（Debug 包用 development）
 *
 * 未配置时模块自动降级为「什么都不发」，不会影响服务启动。
 */
const fs = require('fs');
const path = require('path');
const http2 = require('http2');
const crypto = require('crypto');

function b64url(buf) {
  return Buffer.from(buf).toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function createPusher(opts) {
  const dataDir = opts.dataDir;
  const isOnline = opts.isOnline || (() => false);
  const unreadFor = opts.unreadFor || (() => 0);
  const nameOf = opts.nameOf || ((id) => '有人');
  const titleOf = opts.titleOf || (() => 'CC');
  const file = path.join(dataDir, 'push-devices.json');

  let devices = {};
  try {
    if (fs.existsSync(file)) devices = JSON.parse(fs.readFileSync(file, 'utf8')) || {};
  } catch (e) {
    devices = {};
  }

  let saveTimer = null;
  function save() {
    if (saveTimer) return;
    saveTimer = setTimeout(() => {
      saveTimer = null;
      try {
        fs.mkdirSync(dataDir, { recursive: true });
        fs.writeFileSync(file, JSON.stringify(devices));
      } catch (e) {
        console.error('[push] 保存设备失败', e.message);
      }
    }, 400);
  }

  /* ---------------- APNs 连接与鉴权 ---------------- */
  const cfg = {
    keyFile: process.env.APNS_KEY_FILE || '',
    keyId: process.env.APNS_KEY_ID || '',
    teamId: process.env.APNS_TEAM_ID || '',
    topic: process.env.APNS_TOPIC || '',
    env: process.env.APNS_ENV || 'production',
  };
  try {
    const cfgFile = path.join(__dirname, 'cc-push.config.json');
    if (fs.existsSync(cfgFile)) Object.assign(cfg, JSON.parse(fs.readFileSync(cfgFile, 'utf8')));
  } catch (e) {
    /* 配置文件坏了就用环境变量 */
  }

  let key = null;
  if (cfg.keyFile && fs.existsSync(cfg.keyFile)) {
    key = fs.readFileSync(cfg.keyFile, 'utf8');
  }
  const enabled = !!(key && cfg.keyId && cfg.teamId && cfg.topic);
  if (!enabled) {
    console.warn('[push] APNs 未配置，推送将不会发送（其它功能不受影响）');
  }

  const host = cfg.env === 'development' ? 'https://api.sandbox.push.apple.com' : 'https://api.push.apple.com';
  let client = null;
  let jwt = '';
  let jwtAt = 0;

  function token() {
    const now = Date.now();
    if (jwt && now - jwtAt < 45 * 60 * 1000) return jwt;
    const header = b64url(JSON.stringify({ alg: 'ES256', kid: cfg.keyId }));
    const payload = b64url(JSON.stringify({ iss: cfg.teamId, iat: Math.floor(now / 1000) }));
    const input = `${header}.${payload}`;
    const sig = crypto.createSign('SHA256').update(input).sign({ key, dsaEncoding: 'ieee-p1363' });
    jwt = `${input}.${b64url(sig)}`;
    jwtAt = now;
    return jwt;
  }

  function conn() {
    if (client && !client.closed && !client.destroyed) return client;
    client = http2.connect(host);
    client.on('error', (e) => {
      console.error('[push] APNs 连接错误', e.message);
      client = null;
    });
    client.on('close', () => {
      client = null;
    });
    return client;
  }

  function sendOne(deviceToken, payload, pushType, priority) {
    return new Promise((resolve) => {
      if (!enabled) return resolve({ ok: false, reason: 'disabled' });
      let req;
      try {
        req = conn().request({
          ':method': 'POST',
          ':path': `/3/device/${deviceToken}`,
          authorization: `bearer ${token()}`,
          'apns-topic': cfg.topic,
          'apns-push-type': pushType,
          'apns-priority': String(priority),
          'apns-expiration': '0',
        });
      } catch (e) {
        return resolve({ ok: false, reason: e.message });
      }
      let status = 0;
      let body = '';
      req.on('response', (headers) => {
        status = headers[':status'];
      });
      req.setEncoding('utf8');
      req.on('data', (c) => {
        body += c;
      });
      req.on('end', () => resolve({ ok: status === 200, status, body }));
      req.on('error', (e) => resolve({ ok: false, reason: e.message }));
      req.end(JSON.stringify(payload));
    });
  }

  /* ---------------- 设备登记 ---------------- */
  function register(userId, deviceToken, platform, env) {
    const t = String(deviceToken || '').trim().toLowerCase();
    if (!userId) return { error: '缺少用户' };
    if (!/^[0-9a-f]{64,200}$/.test(t)) return { error: '设备令牌格式不对' };
    const list = Array.isArray(devices[userId]) ? devices[userId] : [];
    const exist = list.find((d) => d.token === t);
    if (exist) {
      exist.at = Date.now();
      exist.env = env || exist.env;
      devices[userId] = list;
    } else {
      list.push({ token: t, platform: platform || 'ios', env: env || cfg.env, at: Date.now() });
      /* 一个用户最多留 6 台设备 */
      devices[userId] = list.slice(-6);
    }
    save();
    return { count: devices[userId].length };
  }

  function unregister(deviceToken) {
    const t = String(deviceToken || '').trim().toLowerCase();
    for (const uid of Object.keys(devices)) {
      devices[uid] = (devices[uid] || []).filter((d) => d.token !== t);
      if (!devices[uid].length) delete devices[uid];
    }
    save();
  }

  /* ---------------- 业务：新消息通知 ---------------- */
  async function notifyMessage({ convId, message, senderId, participants }) {
    if (!enabled || !message) return;
    const targets = (participants || []).filter((uid) => uid && uid !== senderId);
    const senderName = message.fromName || nameOf(senderId);
    const body = previewOf(message);
    for (const uid of targets) {
      /* 正在网页版/App 前台在线的人不打扰 */
      if (isOnline(uid)) continue;
      const list = devices[uid] || [];
      for (const d of list) {
        const payload = {
          aps: {
            alert: { title: senderName, body },
            sound: 'default',
            badge: Math.max(1, Math.min(99, Number(unreadFor(uid)) || 1)),
            'thread-id': convId,
          },
          convId,
          from: senderId,
          kind: 'message',
        };
        const r = await sendOne(d.token, payload, 'alert', 10);
        if (r.status === 410 || r.status === 400) {
          /* 卸载/失效的令牌直接清掉 */
          devices[uid] = (devices[uid] || []).filter((x) => x.token !== d.token);
          save();
        }
      }
    }
  }

  function previewOf(m) {
    if (m.recalled) return '消息已撤回';
    switch (m.type) {
      case 'text':
        return String(m.text || '').slice(0, 60);
      case 'image':
        return '[图片]';
      case 'voice':
        return '[语音]';
      case 'video':
        return '[视频]';
      case 'packet':
        return '[红包]';
      case 'transfer':
        return '[转账]';
      case 'gift':
        return '[会员卡]';
      default:
        return String(m.text || '[新消息]').slice(0, 60);
    }
  }

  function stats() {
    return {
      enabled,
      env: cfg.env,
      topic: cfg.topic,
      users: Object.keys(devices).length,
      devices: Object.values(devices).reduce((n, l) => n + (l || []).length, 0),
    };
  }

  return { register, unregister, notifyMessage, stats, previewOf };
}

module.exports = createPusher;
