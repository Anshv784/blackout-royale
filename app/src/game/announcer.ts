// The announcer: short voice lines for the night's big moments, recorded with ElevenLabs in the
// same narrator voice as the story intro (public/voice/*.mp3). It listens to the HUD banners, so
// every event that shows a banner can also be heard. Follows the master volume and mute.
import { onBanner } from "./feel";
import { audio } from "./audio";
import { prefs } from "./prefs";

const BY_BANNER: [RegExp, string][] = [
  [/^FIRST BLOOD$/, "first_blood"],
  [/^FINAL THREE$/, "final_three"],
  [/^LAST TWO STANDING$/, "last_two"],
  [/^BLACKOUT IN 10s$/, "blackout_soon"],
  [/^BLACKOUT$/, "blackout"],
  [/^LIGHTS BACK$/, "lights_back"],
  [/^SUPPLY DROP$/, "supply_drop"],
  [/^THE ZONE IS MOVING$/, "zone_moving"],
  [/^FINAL CIRCLE$/, "final_circle"],
  [/^YOU ARE THE KILL LEADER$/, "kill_leader_you"],
  [/^KILL LEADER:/, "kill_leader"],
  [/^YOU'RE DOWN$/, "youre_down"],
  [/^BACK ON YOUR FEET$/, "back_up"],
  [/^PARTNER DOWN$/, "partner_down"],
];

const cache = new Map<string, HTMLAudioElement>();
let current: HTMLAudioElement | null = null;
let lastAt = 0;

function clip(name: string) {
  let a = cache.get(name);
  if (!a) {
    a = new Audio(`/voice/${name}.mp3`);
    a.preload = "auto";
    cache.set(name, a);
  }
  return a;
}

/** Say one line. A newer line cuts off an older one, and two lines never stack within 300 ms. */
export function announce(name: string) {
  if (audio.muted || prefs.volume <= 0) return;
  const now = performance.now();
  if (now - lastAt < 300) return;
  lastAt = now;
  if (current) current.pause();
  const a = clip(name);
  a.volume = Math.min(1, prefs.volume);
  a.currentTime = 0;
  current = a;
  a.play().catch(() => {});
}

let started = false;
/** Start listening to banners (once). */
export function startAnnouncer() {
  if (started) return;
  started = true;
  for (const [, name] of BY_BANNER) clip(name); // warm the cache so the first line isn't late
  clip("victory");
  onBanner((b) => {
    const hit = BY_BANNER.find(([re]) => re.test(b.text));
    if (hit) announce(hit[1]);
  });
}
