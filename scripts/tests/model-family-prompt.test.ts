import { expect, test } from "bun:test";
import { homedir } from "node:os";
import { join } from "node:path";

import {
  agentDir,
  familyDocDir,
  injectFamilyDoc,
  pickFamilyDoc,
} from "../../home/files/config/omp/extensions/model-family-prompt";

test("pickFamilyDoc matches a family stem inside provider/model-id", () => {
  expect(
    pickFamilyDoc("sakura-work/preview/deepseek-v4.1-flash-1017", [
      "glm.md",
      "deepseek.md",
    ]),
  ).toBe("deepseek.md");
});

test("pickFamilyDoc prefers the longest stem and ignores case", () => {
  const names = ["sakura.md", "Sakura-Work.md", "note.txt", ".hidden.md"];
  expect(pickFamilyDoc("sakura-work/preview/glm-5.3-flash", names)).toBe(
    "Sakura-Work.md",
  );
});

test("pickFamilyDoc returns undefined when nothing matches", () => {
  expect(pickFamilyDoc("sakura/preview/glm-5.3-flash", ["deepseek.md"])).toBeUndefined();
  expect(pickFamilyDoc("sakura/preview/glm-5.3-flash", ["glm"])).toBeUndefined();
  expect(pickFamilyDoc("sakura/preview/glm-5.3-flash", [".md"])).toBeUndefined();
});

test("injectFamilyDoc adds one block after block 0 and keeps the rest in order", () => {
  const base = ["instructions", "eval prelude", "<project-context>"];
  expect(injectFamilyDoc(base, "  # Family\nbody\n")).toEqual([
    "instructions",
    "# Family\nbody",
    "eval prelude",
    "<project-context>",
  ]);
});

test("injectFamilyDoc is a no-op for empty text and for text already present", () => {
  const base = ["instructions", "existing body"];
  expect(injectFamilyDoc(base, "   \n")).toEqual(base);
  expect(injectFamilyDoc(base, "existing body")).toEqual(base);
});

test("injectFamilyDoc becomes the only block when the base is empty", () => {
  expect(injectFamilyDoc([], "doc")).toEqual(["doc"]);
});

test("agentDir follows profiles and the native directory overrides", () => {
  expect(agentDir({})).toBe(join(homedir(), ".omp", "agent"));
  expect(agentDir({ PI_CODING_AGENT_DIR: "/tmp/agent" })).toBe("/tmp/agent");
  expect(agentDir({ PI_PROFILE: "work", PI_CODING_AGENT_DIR: "/tmp/agent" })).toBe(
    join(homedir(), ".omp", "profiles", "work", "agent"),
  );
  expect(agentDir({ PI_CONFIG_DIR: ".config/omp" })).toBe(
    join(homedir(), ".config/omp", "agent"),
  );
  expect(familyDocDir({ PI_CODING_AGENT_DIR: "/tmp/agent" })).toBe(
    join("/tmp/agent", "prompts", "model-family"),
  );
});

test("model-id fragment filenames match under either provider", () => {
  const names = ["deepseek-v4.1-flash-1017.md", "glm-5.3-flash.md"];
  expect(pickFamilyDoc("sakura/preview/DeepSeek-V4.1-Flash-1017", names)).toBe(
    "deepseek-v4.1-flash-1017.md",
  );
  expect(pickFamilyDoc("sakura-work/preview/DeepSeek-V4.1-Flash-1017", names)).toBe(
    "deepseek-v4.1-flash-1017.md",
  );
  expect(pickFamilyDoc("sakura/preview/GLM-5.3-Flash", names)).toBe("glm-5.3-flash.md");
  expect(pickFamilyDoc("sakura-work/preview/GLM-5.3-Flash", names)).toBe(
    "glm-5.3-flash.md",
  );
});

test("a family stem does not match a different model", () => {
  expect(
    pickFamilyDoc("sakura/preview/GLM-5.3-Flash", ["deepseek-v4.1-flash-1017.md"]),
  ).toBeUndefined();
});
