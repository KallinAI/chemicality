import {test} from "node:test";
import assert from "node:assert/strict";
import {readFileSync, readdirSync} from "node:fs";
import {scoreSave, creaturePoints} from "./score.mjs";
import elements from "../data/elements.json" with {type: "json"};

test("the element registry covers every playable model and matches primary rarities", () => {
  const dir = new URL("../data/creatures/", import.meta.url);
  const models = readdirSync(dir).filter(file => file.endsWith(".json") && !file.startsWith("_")).sort();
  assert.deepEqual(elements.flatMap(element => element.models ?? []).map(id => id + ".json").sort(), models);
  for (const element of elements.filter(entry => entry.models?.length)) {
    const creature = JSON.parse(readFileSync(new URL(element.models[0] + ".json", dir), "utf8"));
    assert.equal(element.rarity, creature.rarity, element.symbol);
  }
});

test("stages are worth more when deeper, in a later region, and won with more reactor health", () => {
  assert.equal(scoreSave({cleared: {nw1: true}}).score, 100);
  assert.equal(scoreSave({cleared: {nw1: true}, best: {nw1: 100}}).score, 150);
  // Rust Hollow taken on third: two regions came first, so its waves were harder.
  assert.equal(scoreSave({cleared: {nw1: true}, route: ["n", "s", "nw"]}).score, 150);
  assert.equal(scoreSave({cleared: {nw1: true, beacon: true, nope: true}}).stages, 2);
  assert.equal(scoreSave({cleared: {beacon: true}}).score, 2000);
});

test("each species counts once, at its best level, and rarer and higher-level creatures count more", () => {
  assert.equal(creaturePoints("common", 1), 55);
  assert.equal(creaturePoints("rare", 100), 1200);
  assert.ok(creaturePoints("rare", 10) > creaturePoints("common", 10));
  assert.ok(creaturePoints("legendary", 10) > creaturePoints("rare", 10));
  assert.equal(creaturePoints("common", 500), creaturePoints("common", 100));
  const save = {machines: [{model: "Cu", level: 10}, {model: "Cu", level: 30}, {model: "Au", level: 5}, {model: "nope", level: 99}]};
  assert.deepEqual(scoreSave(save), {score: creaturePoints("common", 30) + creaturePoints("uncommon", 5), stages: 0, creatures: 2,
    stagePoints: 0, squadPoints: creaturePoints("common", 30) + creaturePoints("uncommon", 5)});
  assert.deepEqual(scoreSave(null), {score: 0, stages: 0, creatures: 0, stagePoints: 0, squadPoints: 0});
});

test("legacy Carbon builds count once at the highest level", () => {
  const save = {machines: [
    {model: "Gr", element: "Gr", level: 12},
    {model: "Dm", element: "C", level: 50},
    {model: "Fu", level: 20},
    {model: "Og", level: 40},
  ]};
  const score = creaturePoints("common", 50) + creaturePoints("legendary", 40);
  assert.deepEqual(scoreSave(save), {score, stages: 0, creatures: 2, stagePoints: 0, squadPoints: score});
});
