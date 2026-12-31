// Paths and labels describe the released app. Change the version only after checking the settings tabs.
export const guideVersion = "0.16.0";

export const sections = [
  { id: "general", topics: ["login", "language"] },
  { id: "display", topics: ["menu", "panel"] },
  { id: "cooling", topics: ["permission", "presets", "curve", "timer"] },
  { id: "alerts", topics: ["temperature", "history"] },
  { id: "troubleshooting", topics: ["readings", "response"] },
] as const;

type Section = (typeof sections)[number];

export interface Guide {
  intro: string;
  contents: string;
  headings: Record<Section["id"], string>;
  answers: Record<Section["topics"][number], [question: string, path: string, answer: string]>;
}
