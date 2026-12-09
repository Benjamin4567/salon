#!/usr/bin/env node
'use strict';

const tls = require('tls');
const { constants } = require('crypto');
const path = require('path');
const os = require('os');

const host = process.argv[2] || '192.168.0.53';
const waitSec = Number(process.argv[3] || 20);
const tools = path.join(os.homedir(), 'dorita980-tools');
let discovery;
try {
  discovery = require(path.join(tools, 'node_modules/dorita980/lib/discovery'));
} catch (_) {
  discovery = null;
}

console.log('Cible:', host);
console.log(
  'Sur le Roomba (base, allumé): maintiens HOME ~2s jusqu’aux bips / Wi‑Fi clignote.',
);
console.log('App iRobot fermée. Attente', waitSec, 's…');

setTimeout(run, waitSec * 1000);

function run() {
  if (discovery) {
    discovery.getRobotPublicInfo(host, function (e, robotData) {
      console.log('Robot Data:', e || robotData);
    });
  }

  const packet = 'f005efcc3b2900';
  const tlsOptions = {
    timeout: 15000,
    rejectUnauthorized: false,
    ciphers: process.env.ROBOT_CIPHERS || 'AES128-SHA256,TLS_AES_256_GCM_SHA384',
  };
  if (constants && constants.SSL_OP_LEGACY_SERVER_CONNECT) {
    tlsOptions.secureOptions = constants.SSL_OP_LEGACY_SERVER_CONNECT;
  }

  let sliceFrom = 13;
  console.log('Connexion TLS :8883 …');
  const client = tls.connect(8883, host, tlsOptions, function () {
    console.log('Connecté — envoi requête password');
    client.write(Buffer.from(packet, 'hex'));
  });

  client.on('data', function (data) {
    if (data.length === 2) {
      sliceFrom = 9;
      return;
    }
    if (data.length <= 7) {
      console.log('Échec: rappuie HOME puis relance.');
      console.log('data len=', data.length, data);
    } else {
      const pass = Buffer.from(data).slice(sliceFrom).toString();
      console.log('Password=>', pass, '<= (toute la chaîne)');
      // hostname often contains blid for local method; password is enough for HA with discovery
    }
    client.end();
    process.exit(0);
  });

  client.on('error', function (err) {
    console.error('Erreur TLS:', err.message);
    console.error('Le robot doit être en mode appairage (HOME) et joignable.');
    process.exit(1);
  });

  setTimeout(function () {
    console.error('Timeout 20s — HOME pas détecté ou IP incorrecte.');
    process.exit(1);
  }, 20000);
}
