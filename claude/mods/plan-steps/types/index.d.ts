export type PlanItem = { state: 'done' | 'current' | 'todo'; text: string }
export type Plan = { title: string; items: PlanItem[] }

declare module 'claude-code' {
  interface PluginState {
    'plan-steps': { plan: Shaped<Plan> }
  }
}
