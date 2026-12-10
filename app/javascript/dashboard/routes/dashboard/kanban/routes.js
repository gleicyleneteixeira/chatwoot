import { frontendURL } from 'dashboard/helper/URLHelper';
import KanbanIndex from './pages/KanbanIndex.vue';
import ConversationKanbanIndex from './pages/ConversationKanbanIndex.vue';
import SchedulesIndex from './pages/SchedulesIndex.vue';

export const routes = [
  {
    path: frontendURL('accounts/:accountId/kanban'),
    name: 'kanban_dashboard',
    component: KanbanIndex,
    meta: {
      permissions: ['administrator', 'agent'],
    },
  },
  {
    path: frontendURL('accounts/:accountId/conversation-kanban'),
    name: 'conversation_kanban',
    component: ConversationKanbanIndex,
    meta: {
      permissions: ['administrator', 'agent'],
    },
  },
  {
    path: frontendURL('accounts/:accountId/schedules'),
    name: 'kanban_schedules',
    component: SchedulesIndex,
    meta: {
      permissions: ['administrator', 'agent'],
    },
  },
];
