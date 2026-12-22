import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { Plan, PlanItem } from '../types'

// Claude sets the plan with the set_plan tool. Each session has its own plan.
const TOOL = 'set_plan'
const PANE = 'plan-steps'
const STATES: readonly PlanItem['state'][] = ['done', 'current', 'todo']

const plan = atom({ plugin: 'plan-steps', key: 'plan' } as const, { title: '', items: [] }, { shape: 'plan-1' })

const DESCRIPTION = [
  'Shows the steps of your current plan to the person, in a pane at the right of the terminal and the current',
  'step in the status line. Call it when you start work that has several steps, and again each time a step',
  'starts, finishes or is skipped. Send the whole list each time. Keep each step text short, under 40',
  'characters. Mark one step "current", the steps finished or skipped "done", and the rest "todo".',
  'Send an empty steps list to clear the plan.',
].join(' ')

const INPUT_SCHEMA = {
  type: 'object',
  properties: {
    title: { type: 'string', description: 'A short title for the plan, for example the ticket id.' },
    steps: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          text: { type: 'string' },
          state: { type: 'string', enum: STATES },
        },
        required: ['text', 'state'],
      },
    },
  },
  required: ['title', 'steps'],
}

// The tool's arguments as the model sent them. Anything that is not a step is left out.
function parse(input: { title?: unknown; steps?: unknown }): Plan {
  const steps = Array.isArray(input.steps) ? input.steps : []
  const items: PlanItem[] = []

  for (const step of steps) {
    const { text, state } = (step ?? {}) as { text?: unknown; state?: unknown }
    const known = STATES.find(one => one === state)
    if (typeof text === 'string' && known) items.push({ state: known, text })
  }

  return { title: typeof input.title === 'string' ? input.title : '', items }
}

async function openPane($: EngineInterface, { title, items }: Plan): Promise<void> {
  const longest = Math.max(title.length, ...items.map(item => item.text.length + 4))
  await $.ui.open({ id: PANE, title: 'Plan', columns: Math.max(24, longest + 2) })
}

// The status line names the current step, so it shows outside the fullscreen layout too.
function showStatus($: EngineInterface, { items }: Plan): void {
  const current = items.find(item => item.state === 'current')
  $.ui.status(current ? `▸ ${current.text}` : undefined)
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.tool.register({
      name: TOOL,
      title: 'Plan steps',
      description: DESCRIPTION,
      inputSchema: INPUT_SCHEMA,
      isDeferred: false,
    })
    await $.command.register({ name: 'plan-steps', description: 'Show the plan steps pane' })

    // A reload keeps the plan of the session, so show it again.
    const current = await read($, plan)
    showStatus($, current)
    if (current.items.length > 0) void openPane($, current)

    return next(e)
  })

  on('tool.run', { tool: 'mcp__plan-steps__set_plan' }, async ($, e) => {
    const next = parse(e as { title?: unknown; steps?: unknown })
    await update($, plan, () => next)
    showStatus($, next)
    if (next.items.length > 0) void openPane($, next)

    return { result: next.items.length > 0 ? `Plan shown: ${next.items.length} steps.` : 'Plan cleared.' }
  }).catch(() => ({ deny: 'The plan-steps mod could not update the plan.' }))

  on('command.run', { command: 'plan-steps' }, async $ => {
    await openPane($, await read($, plan))
    return { text: 'Plan steps pane opened.' }
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text } = $.ui.resolve(e)
    const { title, items } = await read($, plan)
    const current = items.find(item => item.state === 'current')

    return (
      <Box flexDirection="column">
        <Text bold>{title || 'No plan'}</Text>
        {current && (
          <Text bold color="yellow">
            Now: {current.text}
          </Text>
        )}
        <Text> </Text>
        {items.map(item =>
          item.state === 'done' ? (
            <Text color="green" dimColor>
              ✓ {item.text}
            </Text>
          ) : item.state === 'current' ? (
            <Text bold inverse color="yellow">
              {` ▸ ${item.text} `}
            </Text>
          ) : (
            <Text dimColor>· {item.text}</Text>
          ),
        )}
      </Box>
    )
  })
}
