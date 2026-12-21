// Leaderboard score, worked out from a save so every player is scored the same way. Two parts:
//
// Chemicality awards 250 per distinct mission. In Chain Reaction each cleared stage is worth more the deeper it is (ring, boss, mastery, the beacon) and
// the later its region was taken on, since each region finished first makes the next one's waves
// harder (Game.region_tier). Up to half again for the most reactor health a win left (save.best).
//
// Squad: each creature species owned, by rarity and level. Rare creatures are worth more to begin
// with and more per level. Only the highest level of a species counts, so duplicates add nothing.
import defenseScores from "./defense-scores.json" with {type: "json"};
import regions from "../data/regions.json" with {type: "json"};
import elements from "../data/elements.json" with {type: "json"};

// Bump when the rules change: stored scores from older rules are worked out again (leaderboard.mjs).
export const SCORE_VERSION = 2;
export const LEVEL_CAP = 100;
const TIER_STEP = 0.25;
const MAX_TIER = 7;
export const CREATURE_POINTS = {
  common: {base: 50, level: 5},
  uncommon: {base: 100, level: 7},
  rare: {base: 200, level: 10},
  legendary: {base: 300, level: 13},
};

const STAGES = new Map(Object.entries(defenseScores).map(([id, [region, points]]) => [id, {region, points}]));
const MISSIONS = new Set(regions.flatMap(({id}) => [id + "-1", id + "-2"]));
const ELEMENT_NUMBER_BY_MODEL = new Map(elements.flatMap(element => (element.models ?? []).map(id => [id, element.number])));
const isObject = value => value !== null && typeof value === "object" && !Array.isArray(value);

export function creaturePoints(rarity, level) {
  const worth = CREATURE_POINTS[rarity] ?? CREATURE_POINTS.common;
  return worth.base + worth.level * Math.min(LEVEL_CAP, Math.max(1, Math.floor(Number(level) || 1)));
}

export function scoreSave(save, game = "") {
  const shooter = game === "chemicality";
  const entries = shooter ? save?.field_missions : save?.cleared;
  const cleared = isObject(entries) ? Object.keys(entries).filter(id => entries[id] && (shooter ? MISSIONS : STAGES).has(id)) : [];
  const best = isObject(save?.best) ? save.best : {};
  const route = Array.isArray(save?.route) ? save.route : [];
  let stages = 0;
  for (const id of cleared) {
    if (shooter) {
      stages += 250;
      continue;
    }
    const {points, region} = STAGES.get(id);
    const tier = Math.min(MAX_TIER, Math.max(0, route.indexOf(region)));
    const health = Math.min(100, Math.max(0, Number(best[id]) || 0));
    stages += Math.floor(points * (1 + TIER_STEP * tier) * (1 + health / 200));
  }
  const levels = new Map();
  for (const creature of Array.isArray(save?.machines) ? save.machines : []) {
    const number = ELEMENT_NUMBER_BY_MODEL.get(creature?.model);
    if (number === undefined) continue;
    levels.set(number, Math.max(levels.get(number) ?? 0, Number(creature.level) || 1));
  }
  let squad = 0;
  for (const [number, level] of levels) squad += creaturePoints(elements[number - 1].rarity, level);
  return {score: stages + squad, stages: cleared.length, creatures: levels.size, stagePoints: stages, squadPoints: squad};
}
