# ADR 1: Provider (ChangeNotifier) or Riverpod for state

Status: accepted, 2026-12-18

## Context

The app has two pieces of shared state: attendance (with offline sync) and leave requests. Both fetch from the API, keep a list, and need loading, error and empty states. Widgets must stay dumb. The first task asked for a Provider `ChangeNotifier`, so this choice was partly made for us.

## Options

**Provider with ChangeNotifier**
- Already in the app, tested and understood.
- Little to learn: a class, `notifyListeners()`, `context.watch`.
- State flags (`isLoading`, `error`, `hasData`) and safety checks are written by hand.

**Riverpod**
- `AsyncValue` gives loading, error and data in one type, so fewer hand-written flags.
- Providers are declared globally and checked at compile time, and they can be read without a `BuildContext` (for example from a sync service).
- Tests can override a provider easily.
- A new set of ideas (`ref`, notifiers) and a second set of conventions to learn.

## Decision

Keep Provider. Two providers are manageable, the hard part of this app is offline sync and not state wiring, and rewriting working, tested code mid-project adds risk for no user-visible gain.

## Consequences (what this costs)

- **Hand-written guards, written twice.** Both providers carry the same `_disposed` check and `_loadId` check for stale answers. Forgetting one is exactly the "notifyListeners after dispose" crash. Riverpod would handle part of this for us.
- **Copy-paste of the loading/error pattern.** `LeaveProvider` repeats about 25 lines from `AttendanceProvider`. A third provider would make this worth fixing.
- **Runtime lookup.** `context.watch<T>()` fails at runtime, not compile time, if a provider is missing above the screen. 8 call sites in 6 files depend on this.
- **Providers cannot easily use each other.** If approved leave ever has to block a check-in, I would need `ProxyProvider` or wiring in `main.dart`. This is where Riverpod is clearly better.

## When to revisit

Move to Riverpod if a third provider is added, if one provider needs to read another, or if a state bug like the ones above appears again. The move should be bounded: the two provider classes plus the 6 files above. I have not measured it, so treat that as an estimate.
