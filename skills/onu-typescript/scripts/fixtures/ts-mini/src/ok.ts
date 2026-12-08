export function ready(name: string): { kind: "ready"; name: string } {
  return { kind: "ready", name };
}
