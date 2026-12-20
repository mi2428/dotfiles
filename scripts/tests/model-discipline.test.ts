import { expect, test } from "bun:test";
import { mkdirSync, mkdtempSync, writeFileSync } from "node:fs";
import { homedir, tmpdir } from "node:os";
import { join } from "node:path";

import {
  disciplineDir,
  disciplineFor,
  pickDiscipline,
} from "../../home/files/config/ai/discipline/lib.js";

const MODELS = ["deepseek-v4.1-flash-1017.md", "glm-5.3-flash.md"];

function seed(docs: Record<string, string>): NodeJS.ProcessEnv {
  const root = mkdtempSync(join(tmpdir(), "discipline-"));
  const models = join(root, "ai", "discipline", "models");
  mkdirSync(models, { recursive: true });
  for (const [name, body] of Object.entries(docs)) writeFileSync(join(models, name), body);
  return { XDG_CONFIG_HOME: root };
}

test("disciplineDir follows XDG_CONFIG_HOME and defaults under the home config", () => {
  expect(disciplineDir({})).toBe(join(homedir(), ".config", "ai", "discipline", "models"));
  expect(disciplineDir({ XDG_CONFIG_HOME: "/tmp/xdg" })).toBe(
    join("/tmp/xdg", "ai", "discipline", "models"),
  );
});

test("pickDiscipline matches a model-id fragment inside provider/model-id", () => {
  expect(pickDiscipline("sakura/preview/DeepSeek-V4.1-Flash-1017", MODELS)).toBe(
    "deepseek-v4.1-flash-1017.md",
  );
  expect(pickDiscipline("sakura-work/preview/GLM-5.3-Flash", MODELS)).toBe("glm-5.3-flash.md");
});

test("pickDiscipline prefers the longest stem and ignores case, dotfiles, and non-Markdown", () => {
  const names = ["glm.md", "GLM-5.3-Flash.md", "notes.txt", ".hidden.md"];
  expect(pickDiscipline("sakura/preview/glm-5.3-flash", names)).toBe("GLM-5.3-Flash.md");
  expect(pickDiscipline("sakura/preview/glm-5.3-flash", ["glm", ".md"])).toBeUndefined();
  expect(pickDiscipline("sakura/preview/deepseek-v4.1", ["glm.md"])).toBeUndefined();
});

test("disciplineFor returns the matched document for either provider prefix", () => {
  const env = seed({
    "deepseek-v4.1-flash-1017.md": "  DeepSeek discipline\n",
    "glm-5.3-flash.md": "GLM discipline\n",
  });
  for (const provider of ["sakura", "sakura-work"]) {
    expect(
      disciplineFor({ provider, id: "preview/DeepSeek-V4.1-Flash-1017" }, env),
    ).toBe("DeepSeek discipline");
    expect(disciplineFor({ provider, id: "preview/GLM-5.3-Flash" }, env)).toBe("GLM discipline");
  }
});

test("disciplineFor accepts the opencode model ref shape", () => {
  const env = seed({ "glm-5.3-flash.md": "GLM discipline" });
  expect(disciplineFor({ providerID: "sakura-work", id: "preview/GLM-5.3-Flash" }, env)).toBe(
    "GLM discipline",
  );
});

test("disciplineFor is undefined for an unmatched model, an empty document, or no directory", () => {
  const env = seed({ "glm-5.3-flash.md": "   \n" });
  expect(disciplineFor({ provider: "sakura", id: "preview/GLM-5.3-Flash" }, env)).toBeUndefined();
  expect(
    disciplineFor({ provider: "sakura", id: "preview/DeepSeek-V4.1-Flash-1017" }, env),
  ).toBeUndefined();
  expect(
    disciplineFor({ provider: "sakura", id: "preview/GLM-5.3-Flash" }, {
      XDG_CONFIG_HOME: mkdtempSync(join(tmpdir(), "discipline-empty-")),
    }),
  ).toBeUndefined();
  expect(disciplineFor({}, env)).toBeUndefined();
});
