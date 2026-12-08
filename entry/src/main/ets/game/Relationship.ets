export interface Relation {
  trust: number;
  disclosure: number;
  boundary: number;
}

export interface Personality {
  trustPropensity: number;
  speed: number;
  boundaryStrength: number;
  rejectionSensitivity: number;
  openness: number;
}

export interface RelationshipEvent {
  kind: string;
  intensity: number;
  severity: number;
}

export interface RelationshipUpdate {
  next: Relation;
  delta: Relation;
}

export const WARM: Personality = {
  trustPropensity: 0.8, speed: 0.8, boundaryStrength: 0.25, rejectionSensitivity: 0.4, openness: 0.85
};
export const RESERVED: Personality = {
  trustPropensity: 0.25, speed: 0.22, boundaryStrength: 0.85, rejectionSensitivity: 0.65, openness: 0.3
};

export function initialRelation(): Relation {
  return { trust: 0.25, disclosure: 0.12, boundary: 0.15 };
}

export function isUnit(value: number): boolean {
  return typeof value === 'number' && Number.isFinite(value) && value >= 0 && value <= 1;
}

function effectsFor(kind: string): Relation {
  switch (kind) {
    case 'support': return { trust: 0.8, disclosure: 0, boundary: 0 };
    case 'boundary_respect': return { trust: 0.5, disclosure: 0, boundary: 0.55 };
    case 'boundary_violation': return { trust: -0.7, disclosure: -0.8, boundary: -1 };
    default: throw new Error('Unknown relationship event');
  }
}

function updateValue(current: number, effect: number, rate: number, event: RelationshipEvent): number {
  if (effect === 0) {
    return current;
  }
  // v1.12 uses unit reliability and gates for these authored player events.
  const negative = effect < 0;
  const shock = negative ? 1 + 4 * event.severity ** 2 : 1;
  const strength = event.intensity * Math.abs(effect) * shock * rate * (negative ? 0.23 : 0.034);
  const margin = negative ? current : 1 - current;
  const adjustment = Math.min(negative ? 0.4 : 0.04, margin * (1 - Math.exp(-strength)));
  const value = negative ? current - adjustment : current + adjustment;
  return Math.max(0, Math.min(1, value));
}

export function updateRelation(
  current: Relation, personality: Personality, event: RelationshipEvent
): RelationshipUpdate {
  if (![current.trust, current.disclosure, current.boundary, personality.trustPropensity, personality.speed,
    personality.boundaryStrength, personality.rejectionSensitivity, personality.openness, event.intensity,
    event.severity].every(isUnit)) {
    throw new Error('Invalid relationship input');
  }
  const effects = effectsFor(event.kind);
  const speed = 0.35 + 1.3 * personality.speed;
  const sensitivity = 0.7 + 0.8 * personality.rejectionSensitivity;
  const guarded = sensitivity * (1 + 0.5 * personality.boundaryStrength);
  const trustRate = effects.trust < 0 ? sensitivity : speed * (0.35 + 1.3 * personality.trustPropensity);
  const disclosureRate = effects.disclosure < 0 ? guarded : speed * (0.35 + 1.3 * personality.openness);
  const boundaryRate = effects.boundary < 0 ? guarded : speed * (1 - 0.7 * personality.boundaryStrength);
  const next: Relation = {
    trust: updateValue(current.trust, effects.trust, trustRate, event),
    disclosure: updateValue(current.disclosure, effects.disclosure, disclosureRate, event),
    boundary: updateValue(current.boundary, effects.boundary, boundaryRate, event)
  };
  return {
    next,
    delta: {
      trust: next.trust - current.trust,
      disclosure: next.disclosure - current.disclosure,
      boundary: next.boundary - current.boundary
    }
  };
}
