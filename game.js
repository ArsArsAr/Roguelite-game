const canvas = document.querySelector("#game");
const ctx = canvas.getContext("2d");

const ui = {
  hpBar: document.querySelector("#hpBar"),
  hpText: document.querySelector("#hpText"),
  xpBar: document.querySelector("#xpBar"),
  xpText: document.querySelector("#xpText"),
  levelText: document.querySelector("#levelText"),
  timeText: document.querySelector("#timeText"),
  killsText: document.querySelector("#killsText"),
  startOverlay: document.querySelector("#startOverlay"),
  upgradeOverlay: document.querySelector("#upgradeOverlay"),
  upgradeCards: document.querySelector("#upgradeCards"),
  gameOverOverlay: document.querySelector("#gameOverOverlay"),
  finalStats: document.querySelector("#finalStats"),
  startButton: document.querySelector("#startButton"),
  restartButton: document.querySelector("#restartButton"),
};

const keys = new Set();
const mouse = { x: canvas.width / 2, y: canvas.height / 2 };

const TAU = Math.PI * 2;
const WORLD = { width: 2600, height: 1800 };

let state = createState();
let lastTime = 0;

function createState() {
  return {
    mode: "start",
    time: 0,
    kills: 0,
    spawnTimer: 0,
    fireTimer: 0,
    shake: 0,
    camera: { x: 0, y: 0 },
    player: {
      x: WORLD.width / 2,
      y: WORLD.height / 2,
      r: 18,
      hp: 100,
      maxHp: 100,
      level: 1,
      xp: 0,
      nextXp: 8,
      invuln: 0,
      speed: 310,
      damage: 18,
      fireDelay: 0.34,
      projectileSpeed: 690,
      projectileCount: 1,
      pierce: 0,
      magnet: 92,
    },
    enemies: [],
    projectiles: [],
    pickups: [],
    particles: [],
  };
}

const upgrades = [
  {
    name: "Rapid Spark",
    icon: ">>",
    text: "Fire 18% faster.",
    apply: (p) => {
      p.fireDelay = Math.max(0.11, p.fireDelay * 0.82);
    },
  },
  {
    name: "Hotter Shot",
    icon: "+",
    text: "Projectiles deal 7 more damage.",
    apply: (p) => {
      p.damage += 7;
    },
  },
  {
    name: "Fleet Feet",
    icon: "^",
    text: "Move 12% faster.",
    apply: (p) => {
      p.speed *= 1.12;
    },
  },
  {
    name: "Ember Heart",
    icon: "HP",
    text: "Gain 20 max health and heal 20.",
    apply: (p) => {
      p.maxHp += 20;
      p.hp = Math.min(p.maxHp, p.hp + 20);
    },
  },
  {
    name: "Split Flame",
    icon: "*",
    text: "Fire one extra projectile.",
    apply: (p) => {
      p.projectileCount = Math.min(5, p.projectileCount + 1);
    },
  },
  {
    name: "Piercing Coal",
    icon: "o",
    text: "Shots pass through one more enemy.",
    apply: (p) => {
      p.pierce += 1;
    },
  },
  {
    name: "Long Reach",
    icon: "()",
    text: "Pull XP gems from farther away.",
    apply: (p) => {
      p.magnet += 65;
    },
  },
];

window.addEventListener("keydown", (event) => {
  keys.add(event.key.toLowerCase());
  if ((state.mode === "gameover" || state.mode === "start") && event.key === "Enter") {
    startRun();
  }
});

window.addEventListener("keyup", (event) => {
  keys.delete(event.key.toLowerCase());
});

canvas.addEventListener("mousemove", (event) => {
  const rect = canvas.getBoundingClientRect();
  mouse.x = ((event.clientX - rect.left) / rect.width) * canvas.width;
  mouse.y = ((event.clientY - rect.top) / rect.height) * canvas.height;
});

ui.startButton.addEventListener("click", startRun);
ui.restartButton.addEventListener("click", startRun);

function startRun() {
  state = createState();
  state.mode = "playing";
  ui.startOverlay.classList.add("hidden");
  ui.gameOverOverlay.classList.add("hidden");
  ui.upgradeOverlay.classList.add("hidden");
  lastTime = performance.now();
}

function loop(now) {
  const dt = Math.min(0.033, (now - lastTime) / 1000 || 0);
  lastTime = now;

  if (state.mode === "playing") {
    update(dt);
  }

  draw();
  updateUi();
  requestAnimationFrame(loop);
}

function update(dt) {
  state.time += dt;
  state.shake = Math.max(0, state.shake - dt * 24);
  updatePlayer(dt);
  updateCamera();
  updateSpawning(dt);
  updateEnemies(dt);
  updateProjectiles(dt);
  updatePickups(dt);
  updateParticles(dt);
  updateCombat(dt);
}

function updatePlayer(dt) {
  const p = state.player;
  const ax = Number(keys.has("d") || keys.has("arrowright")) - Number(keys.has("a") || keys.has("arrowleft"));
  const ay = Number(keys.has("s") || keys.has("arrowdown")) - Number(keys.has("w") || keys.has("arrowup"));
  const len = Math.hypot(ax, ay) || 1;
  p.x = clamp(p.x + (ax / len) * p.speed * dt, p.r, WORLD.width - p.r);
  p.y = clamp(p.y + (ay / len) * p.speed * dt, p.r, WORLD.height - p.r);
  p.invuln = Math.max(0, p.invuln - dt);
}

function updateCamera() {
  const p = state.player;
  state.camera.x = clamp(p.x - canvas.width / 2, 0, WORLD.width - canvas.width);
  state.camera.y = clamp(p.y - canvas.height / 2, 0, WORLD.height - canvas.height);
}

function updateSpawning(dt) {
  state.spawnTimer -= dt;
  const difficulty = 1 + state.time / 55;
  if (state.spawnTimer <= 0) {
    const count = Math.min(8, Math.floor(2 + state.time / 26));
    for (let i = 0; i < count; i += 1) {
      spawnEnemy(difficulty);
    }
    state.spawnTimer = Math.max(0.32, 1.25 - state.time / 115);
  }
}

function spawnEnemy(difficulty) {
  const side = Math.floor(Math.random() * 4);
  const margin = 80;
  const cam = state.camera;
  let x = cam.x + Math.random() * canvas.width;
  let y = cam.y + Math.random() * canvas.height;
  if (side === 0) y = cam.y - margin;
  if (side === 1) x = cam.x + canvas.width + margin;
  if (side === 2) y = cam.y + canvas.height + margin;
  if (side === 3) x = cam.x - margin;
  x = clamp(x, 30, WORLD.width - 30);
  y = clamp(y, 30, WORLD.height - 30);

  const brute = Math.random() < Math.min(0.32, state.time / 210);
  state.enemies.push({
    x,
    y,
    r: brute ? 25 : 16,
    hp: (brute ? 70 : 30) * difficulty,
    maxHp: (brute ? 70 : 30) * difficulty,
    speed: (brute ? 92 : 145) + Math.random() * 26 + state.time * 0.28,
    damage: brute ? 22 : 13,
    color: brute ? "#8fe36e" : "#e06257",
    xp: brute ? 5 : 2,
    hit: 0,
  });
}

function updateEnemies(dt) {
  const p = state.player;
  for (const enemy of state.enemies) {
    const dx = p.x - enemy.x;
    const dy = p.y - enemy.y;
    const len = Math.hypot(dx, dy) || 1;
    enemy.x += (dx / len) * enemy.speed * dt;
    enemy.y += (dy / len) * enemy.speed * dt;
    enemy.hit = Math.max(0, enemy.hit - dt);
  }
}

function updateProjectiles(dt) {
  for (const shot of state.projectiles) {
    shot.x += shot.vx * dt;
    shot.y += shot.vy * dt;
    shot.life -= dt;
  }
  state.projectiles = state.projectiles.filter(
    (shot) => shot.life > 0 && shot.x > -80 && shot.y > -80 && shot.x < WORLD.width + 80 && shot.y < WORLD.height + 80,
  );
}

function updatePickups(dt) {
  const p = state.player;
  for (const pickup of state.pickups) {
    const dx = p.x - pickup.x;
    const dy = p.y - pickup.y;
    const dist = Math.hypot(dx, dy) || 1;
    if (dist < p.magnet) {
      pickup.x += (dx / dist) * (360 + (p.magnet - dist) * 8) * dt;
      pickup.y += (dy / dist) * (360 + (p.magnet - dist) * 8) * dt;
    }
    if (dist < p.r + pickup.r) {
      p.xp += pickup.value;
      pickup.dead = true;
      burst(pickup.x, pickup.y, "#6ed8e5", 7);
      while (p.xp >= p.nextXp) {
        p.xp -= p.nextXp;
        p.level += 1;
        p.nextXp = Math.floor(p.nextXp * 1.34 + 4);
        showUpgradeChoices();
        break;
      }
    }
  }
  state.pickups = state.pickups.filter((pickup) => !pickup.dead);
}

function updateParticles(dt) {
  for (const particle of state.particles) {
    particle.x += particle.vx * dt;
    particle.y += particle.vy * dt;
    particle.vx *= 0.96;
    particle.vy *= 0.96;
    particle.life -= dt;
  }
  state.particles = state.particles.filter((particle) => particle.life > 0);
}

function updateCombat(dt) {
  const p = state.player;
  state.fireTimer -= dt;
  if (state.fireTimer <= 0 && state.enemies.length > 0) {
    fireWeapon();
    state.fireTimer = p.fireDelay;
  }

  for (const shot of state.projectiles) {
    for (const enemy of state.enemies) {
      if (shot.hitIds.has(enemy)) continue;
      if (circleHit(shot, enemy)) {
        enemy.hp -= shot.damage;
        enemy.hit = 0.08;
        shot.hitIds.add(enemy);
        burst(enemy.x, enemy.y, "#f5b84b", 4);
        if (shot.hitIds.size > shot.pierce) {
          shot.dead = true;
          break;
        }
      }
    }
  }
  state.projectiles = state.projectiles.filter((shot) => !shot.dead);

  for (const enemy of state.enemies) {
    if (enemy.hp <= 0) {
      enemy.dead = true;
      state.kills += 1;
      state.pickups.push({ x: enemy.x, y: enemy.y, r: 8, value: enemy.xp });
      burst(enemy.x, enemy.y, enemy.color, 16);
      continue;
    }

    if (p.invuln <= 0 && circleHit(p, enemy)) {
      p.hp -= enemy.damage;
      p.invuln = 0.62;
      state.shake = 11;
      burst(p.x, p.y, "#ef5d54", 18);
      const dx = p.x - enemy.x;
      const dy = p.y - enemy.y;
      const len = Math.hypot(dx, dy) || 1;
      p.x = clamp(p.x + (dx / len) * 24, p.r, WORLD.width - p.r);
      p.y = clamp(p.y + (dy / len) * 24, p.r, WORLD.height - p.r);
      if (p.hp <= 0) {
        endRun();
      }
    }
  }
  state.enemies = state.enemies.filter((enemy) => !enemy.dead);
}

function fireWeapon() {
  const p = state.player;
  const worldMouse = { x: mouse.x + state.camera.x, y: mouse.y + state.camera.y };
  let angle = Math.atan2(worldMouse.y - p.y, worldMouse.x - p.x);
  const nearest = nearestEnemy();
  if (nearest) angle = Math.atan2(nearest.y - p.y, nearest.x - p.x);

  const spread = p.projectileCount === 1 ? 0 : 0.15;
  const start = -((p.projectileCount - 1) * spread) / 2;
  for (let i = 0; i < p.projectileCount; i += 1) {
    const a = angle + start + i * spread;
    state.projectiles.push({
      x: p.x + Math.cos(a) * 24,
      y: p.y + Math.sin(a) * 24,
      vx: Math.cos(a) * p.projectileSpeed,
      vy: Math.sin(a) * p.projectileSpeed,
      r: 6,
      life: 1.15,
      damage: p.damage,
      pierce: p.pierce,
      hitIds: new Set(),
    });
  }
}

function nearestEnemy() {
  const p = state.player;
  let best = null;
  let bestDist = Infinity;
  for (const enemy of state.enemies) {
    const dist = distanceSq(p, enemy);
    if (dist < bestDist) {
      best = enemy;
      bestDist = dist;
    }
  }
  return best;
}

function showUpgradeChoices() {
  state.mode = "upgrade";
  ui.upgradeCards.innerHTML = "";
  const choices = shuffle([...upgrades]).slice(0, 3);
  for (const upgrade of choices) {
    const button = document.createElement("button");
    button.className = "upgrade-card";
    button.innerHTML = `
      <span class="upgrade-icon">${upgrade.icon}</span>
      <strong>${upgrade.name}</strong>
      <span>${upgrade.text}</span>
    `;
    button.addEventListener("click", () => {
      upgrade.apply(state.player);
      ui.upgradeOverlay.classList.add("hidden");
      state.mode = "playing";
      lastTime = performance.now();
    });
    ui.upgradeCards.appendChild(button);
  }
  ui.upgradeOverlay.classList.remove("hidden");
}

function endRun() {
  state.mode = "gameover";
  ui.finalStats.textContent = `You survived ${formatTime(state.time)} and took down ${state.kills} enemies.`;
  ui.gameOverOverlay.classList.remove("hidden");
}

function draw() {
  const shakeX = state.shake ? (Math.random() - 0.5) * state.shake : 0;
  const shakeY = state.shake ? (Math.random() - 0.5) * state.shake : 0;
  ctx.save();
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  ctx.translate(-state.camera.x + shakeX, -state.camera.y + shakeY);
  drawFloor();
  drawPickups();
  drawProjectiles();
  drawEnemies();
  drawPlayer();
  drawParticles();
  ctx.restore();
}

function drawFloor() {
  ctx.fillStyle = "#151815";
  ctx.fillRect(0, 0, WORLD.width, WORLD.height);
  ctx.strokeStyle = "rgba(245, 237, 220, 0.045)";
  ctx.lineWidth = 1;
  const step = 80;
  for (let x = 0; x <= WORLD.width; x += step) {
    ctx.beginPath();
    ctx.moveTo(x, 0);
    ctx.lineTo(x, WORLD.height);
    ctx.stroke();
  }
  for (let y = 0; y <= WORLD.height; y += step) {
    ctx.beginPath();
    ctx.moveTo(0, y);
    ctx.lineTo(WORLD.width, y);
    ctx.stroke();
  }

  ctx.strokeStyle = "rgba(245, 184, 75, 0.18)";
  ctx.lineWidth = 4;
  ctx.strokeRect(4, 4, WORLD.width - 8, WORLD.height - 8);
}

function drawPlayer() {
  const p = state.player;
  const flicker = p.invuln > 0 && Math.floor(p.invuln * 18) % 2 === 0;
  ctx.save();
  ctx.globalAlpha = flicker ? 0.48 : 1;
  ctx.shadowColor = "#6ed8e5";
  ctx.shadowBlur = 20;
  ctx.fillStyle = "#6ed8e5";
  circle(p.x, p.y, p.r);
  ctx.fill();
  ctx.shadowBlur = 0;
  ctx.fillStyle = "#102023";
  circle(p.x + 6, p.y - 5, 4);
  ctx.fill();
  ctx.restore();
}

function drawEnemies() {
  for (const enemy of state.enemies) {
    ctx.save();
    ctx.shadowColor = enemy.color;
    ctx.shadowBlur = enemy.hit > 0 ? 18 : 0;
    ctx.fillStyle = enemy.hit > 0 ? "#f5eddc" : enemy.color;
    circle(enemy.x, enemy.y, enemy.r);
    ctx.fill();
    ctx.shadowBlur = 0;
    ctx.fillStyle = "rgba(0, 0, 0, 0.28)";
    circle(enemy.x - enemy.r * 0.25, enemy.y - enemy.r * 0.2, enemy.r * 0.22);
    ctx.fill();
    ctx.restore();
  }
}

function drawProjectiles() {
  ctx.save();
  ctx.shadowColor = "#f5b84b";
  ctx.shadowBlur = 16;
  ctx.fillStyle = "#f5b84b";
  for (const shot of state.projectiles) {
    circle(shot.x, shot.y, shot.r);
    ctx.fill();
  }
  ctx.restore();
}

function drawPickups() {
  ctx.save();
  ctx.shadowColor = "#6ed8e5";
  ctx.shadowBlur = 14;
  ctx.fillStyle = "#74e6f0";
  for (const pickup of state.pickups) {
    diamond(pickup.x, pickup.y, pickup.r);
    ctx.fill();
  }
  ctx.restore();
}

function drawParticles() {
  for (const particle of state.particles) {
    ctx.globalAlpha = Math.max(0, particle.life / particle.maxLife);
    ctx.fillStyle = particle.color;
    circle(particle.x, particle.y, particle.r);
    ctx.fill();
  }
  ctx.globalAlpha = 1;
}

function updateUi() {
  const p = state.player;
  ui.hpBar.style.width = `${clamp((p.hp / p.maxHp) * 100, 0, 100)}%`;
  ui.hpText.textContent = `${Math.max(0, Math.ceil(p.hp))} / ${p.maxHp}`;
  ui.xpBar.style.width = `${clamp((p.xp / p.nextXp) * 100, 0, 100)}%`;
  ui.xpText.textContent = `${p.xp} / ${p.nextXp}`;
  ui.levelText.textContent = p.level;
  ui.timeText.textContent = formatTime(state.time);
  ui.killsText.textContent = state.kills;
}

function burst(x, y, color, count) {
  for (let i = 0; i < count; i += 1) {
    const angle = Math.random() * TAU;
    const speed = 50 + Math.random() * 210;
    state.particles.push({
      x,
      y,
      vx: Math.cos(angle) * speed,
      vy: Math.sin(angle) * speed,
      r: 2 + Math.random() * 3,
      color,
      life: 0.25 + Math.random() * 0.35,
      maxLife: 0.6,
    });
  }
}

function circle(x, y, r) {
  ctx.beginPath();
  ctx.arc(x, y, r, 0, TAU);
}

function diamond(x, y, r) {
  ctx.beginPath();
  ctx.moveTo(x, y - r);
  ctx.lineTo(x + r, y);
  ctx.lineTo(x, y + r);
  ctx.lineTo(x - r, y);
  ctx.closePath();
}

function circleHit(a, b) {
  const radius = a.r + b.r;
  return distanceSq(a, b) <= radius * radius;
}

function distanceSq(a, b) {
  const dx = a.x - b.x;
  const dy = a.y - b.y;
  return dx * dx + dy * dy;
}

function clamp(value, min, max) {
  return Math.max(min, Math.min(max, value));
}

function formatTime(seconds) {
  const mins = Math.floor(seconds / 60).toString().padStart(2, "0");
  const secs = Math.floor(seconds % 60).toString().padStart(2, "0");
  return `${mins}:${secs}`;
}

function shuffle(items) {
  for (let i = items.length - 1; i > 0; i -= 1) {
    const j = Math.floor(Math.random() * (i + 1));
    [items[i], items[j]] = [items[j], items[i]];
  }
  return items;
}

requestAnimationFrame(loop);
