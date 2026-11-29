import { frontendURL } from 'dashboard/helper/URLHelper';
import KanbanIndex from './pages/KanbanIndex.vue';

export const routes = [
  {
    path: frontendURL('accounts/:accountId/kanban'),
    name: 'kanban_dashboard',
    component: KanbanIndex,
    meta: {
      permissions: ['administrator', 'agent'],
    },
  },
];
