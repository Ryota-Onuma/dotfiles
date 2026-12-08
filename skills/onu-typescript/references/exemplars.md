# Exemplars

Short pairs. The bad line is the failure pattern, not a style preference.

## State

Bad. Both flags can be true, and `user` can be null when neither flag is set. `user!` throws on `{ loading: false, error: false, user: null }`.

```ts
type View = { loading: boolean; error: boolean; user: User | null };

function label(view: View): string {
  if (view.loading) return "loading";
  if (view.error) return "error";
  return view.user!.name;
}
```

Good. The ready variant is the only one with a user. The `never` assignment is the handbook exhaustiveness check.

```ts
type View = { kind: "loading" } | { kind: "error"; message: string } | { kind: "ready"; user: User };

function label(view: View): string {
  switch (view.kind) {
    case "loading":
      return "loading";
    case "error":
      return view.message;
    case "ready":
      return view.user.name;
    default: {
      const _exhaustiveCheck: never = view;
      return _exhaustiveCheck;
    }
  }
}
```

## Boundary

Bad. The assertion throws away the empty-string case. Callers treat every string as an id.

```ts
type UserId = string & { readonly UserId: unique symbol };

function parseId(raw: string): UserId {
  return raw as UserId;
}
```

Good. The brand is an intersection. Only the parse produces it.

```ts
type UserId = string & { readonly UserId: unique symbol };

function parseId(raw: string): UserId | undefined {
  if (raw.length === 0) return undefined;
  return raw as UserId;
}
```

The `as` on the last line is still an assertion. Keep it inside the parse, after the check, and do not export a way around it. Prefer a project helper that already does this if one exists.

## Satisfies

`satisfies` rejects a typo or a bad property and leaves the inferred type in place. A type annotation on the same object widens the property, which is why `palette.green.toUpperCase()` breaks after you annotate `palette` as `Record<Colors, string | RGB>`. Use `satisfies` for that check. Do not use it to parse untrusted JSON. JSON still needs a parse.
