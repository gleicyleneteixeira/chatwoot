<script setup>
import { ref, computed, onMounted, onUnmounted, nextTick } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore } from 'vuex';
import { useRouter } from 'vue-router';
import { useAccount } from 'dashboard/composables/useAccount';
import { useMapGetter } from 'dashboard/composables/store';
import { useAlert } from 'dashboard/composables';
import { useEmitter } from 'dashboard/composables/emitter';
import { useBulkActions } from 'dashboard/composables/chatlist/useBulkActions';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import Draggable from 'vuedraggable';
import ConversationApi from 'dashboard/api/inbox/conversation';
import { conversationUrl, frontendURL } from 'dashboard/helper/URLHelper';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import ConversationKanbanCard from '../components/ConversationKanbanCard.vue';
import BulkLabelActions from 'dashboard/components/widgets/conversation/conversationBulkActions/BulkLabelActions.vue';
import BulkUpdateActions from 'dashboard/components/widgets/conversation/conversationBulkActions/BulkUpdateActions.vue';
import BulkAgentActions from 'dashboard/components/widgets/conversation/conversationBulkActions/BulkAgentActions.vue';
import BulkTeamActions from 'dashboard/components/widgets/conversation/conversationBulkActions/BulkTeamActions.vue';

const { t } = useI18n();
const store = useStore();
const router = useRouter();
const { accountId } = useAccount();

const STATUSES = ['open', 'pending', 'resolved'];
// Cores diferentes das do print da usuária (azul/amarelo/verde): violeta
// para Aberto, teal para Pendente e rosa para Resolvido, em tons pastéis
// com borda forte no topo da coluna. Legível no modo escuro.
const columnStyle = {
  open: {
    column:
      'bg-violet-50/70 dark:bg-violet-950/25 border-violet-200 dark:border-violet-900',
    header: 'bg-violet-100 dark:bg-violet-950/60 text-violet-800 dark:text-violet-200',
    bar: 'border-violet-500',
    badge: 'bg-violet-500 text-white',
  },
  pending: {
    column:
      'bg-teal-50/70 dark:bg-teal-950/25 border-teal-200 dark:border-teal-900',
    header: 'bg-teal-100 dark:bg-teal-950/60 text-teal-800 dark:text-teal-200',
    bar: 'border-teal-500',
    badge: 'bg-teal-500 text-white',
  },
  resolved: {
    column:
      'bg-rose-50/70 dark:bg-rose-950/25 border-rose-200 dark:border-rose-900',
    header: 'bg-rose-100 dark:bg-rose-950/60 text-rose-800 dark:text-rose-200',
    bar: 'border-rose-500',
    badge: 'bg-rose-500 text-white',
  },
};

const columns = ref({ open: [], pending: [], resolved: [] });
const isLoading = ref(false);
const inboxFilter = ref('');
const searchQuery = ref('');
const lastUpdatedAt = ref(null);
// 15 por coluna de cada vez: a tela abre rápido e o resto vem rolando
// a coluna. A API não devolve total de páginas, então "tem mais" é:
// a página veio cheia (15). Se veio com menos, acabou.
const PAGE_SIZE = 15;
const pageByStatus = ref({ open: 1, pending: 1, resolved: 1 });
const hasMoreByStatus = ref({ open: true, pending: true, resolved: true });
const loadingMoreByStatus = ref({
  open: false,
  pending: false,
  resolved: false,
});
const showSearch = ref(false);
const searchInput = ref(null);

const inboxes = useMapGetter('inboxes/getInboxes');
const accountLabels = useMapGetter('labels/getLabels');
const {
  selectedConversations,
  selectedInboxes,
  selectConversation,
  deSelectConversation,
  isConversationSelected,
  resetBulkActions,
  onAssignAgent,
  onAssignLabels,
  onRemoveLabels,
  onAssignTeamsForBulk,
  onUpdateConversations,
} = useBulkActions();

const isSearching = computed(() => !!searchQuery.value.trim());
const totalCount = computed(
  () =>
    columns.value.open.length +
    columns.value.pending.length +
    columns.value.resolved.length
);
const lastUpdatedLabel = computed(() =>
  lastUpdatedAt.value
    ? t('KANBAN.CONVERSATION_KANBAN_UPDATED_AT', {
        time: lastUpdatedAt.value.toLocaleTimeString('pt-BR'),
      })
    : ''
);

const inboxById = id => (inboxes.value || []).find(inbox => inbox.id === id);

const matchesSearch = conversation => {
  const query = searchQuery.value.trim().toLowerCase();
  if (!query) return true;
  const name = (conversation.meta?.sender?.name || '').toLowerCase();
  const preview = (conversation.messages?.[0]?.content || '').toLowerCase();
  return name.includes(query) || preview.includes(query);
};

const displayedConversations = status => {
  const list = columns.value[status] || [];
  if (!isSearching.value) return list;
  return list.filter(matchesSearch);
};

const appliedLabelsForSelection = computed(() => {
  const applied = new Set();
  selectedConversations.value.forEach(id => {
    const conversation = STATUSES.flatMap(status => columns.value[status]).find(
      item => item.id === id
    );
    (conversation?.labels || []).forEach(label => applied.add(label));
  });
  return Array.from(applied);
});

// Lista de conversas pela API que a lista de conversas já usa:
// GET /api/v1/accounts/:id/conversations?status=&inbox_id=&page=1&per_page=15
// (ConversationApi.get). 15 por coluna, as mais recentes primeiro; o
// resto vem rolando a coluna (loadMore).
const loadColumn = async (status, page = 1) => {
  const { data } = await ConversationApi.get({
    status,
    inboxId: inboxFilter.value ? Number(inboxFilter.value) : undefined,
    assigneeType: 'all',
    page,
    perPage: PAGE_SIZE,
  });
  const payload = data?.data?.payload || [];
  if (page === 1) {
    columns.value[status] = payload;
  } else {
    const seen = new Set(columns.value[status].map(item => item.id));
    columns.value[status] = [
      ...columns.value[status],
      ...payload.filter(item => !seen.has(item.id)),
    ];
  }
  pageByStatus.value[status] = page;
  hasMoreByStatus.value[status] = payload.length === PAGE_SIZE;
};

const loadBoard = async () => {
  isLoading.value = true;
  pageByStatus.value = { open: 1, pending: 1, resolved: 1 };
  hasMoreByStatus.value = { open: true, pending: true, resolved: true };
  const loads = STATUSES.map(status => loadColumn(status));
  try {
    // O quadro aparece quando a primeira coluna chegar; as outras
    // continuam carregando e aparecem sozinhas, sem travar a tela.
    await Promise.race(loads.map(promise => promise.catch(() => null)));
    lastUpdatedAt.value = new Date();
  } finally {
    isLoading.value = false;
  }
  const results = await Promise.allSettled(loads);
  if (results.every(result => result.status === 'rejected')) {
    useAlert(t('KANBAN.CONVERSATION_KANBAN_LOAD_ERROR'));
  }
};

const loadMore = async status => {
  if (
    !hasMoreByStatus.value[status] ||
    loadingMoreByStatus.value[status] ||
    isSearching.value
  ) {
    return;
  }
  loadingMoreByStatus.value[status] = true;
  try {
    await loadColumn(status, pageByStatus.value[status] + 1);
  } catch (error) {
    // Falha silenciosa aqui: a coluna continua com o que já tem e
    // o botão Atualizar recarrega tudo.
  } finally {
    loadingMoreByStatus.value[status] = false;
  }
};

// Rola a coluna até quase o fim e carrega a próxima página de 15.
const onColumnScroll = (status, event) => {
  const el = event.target;
  if (!el) return;
  if (el.scrollTop + el.clientHeight >= el.scrollHeight - 200) {
    loadMore(status);
  }
};

const onShowSearch = async () => {
  showSearch.value = true;
  await nextTick();
  searchInput.value?.focus();
};

const onHideSearch = () => {
  showSearch.value = false;
  searchQuery.value = '';
};

const loadOpenColumn = async () => {
  try {
    await loadColumn('open');
    lastUpdatedAt.value = new Date();
  } catch (error) {
    // Falha silenciosa aqui: o botão Atualizar continua disponível.
  }
};

// Ao vivo, sem clicar em Atualizar: o mesmo mecanismo da lista de
// conversas. O conector ActionCable (helper/actionCable.js) recebe
// 'conversation.created' e despacha addConversation na store, que commita
// ADD_CONVERSATION; 'conversation.status_changed' e 'conversation.updated'
// chegam como UPDATE_CONVERSATION. A inscrição na store reage a esses dois.
const onConversationCreatedLive = conversation => {
  if (!conversation || conversation.status !== 'open') return;
  if (inboxFilter.value && Number(inboxFilter.value) !== conversation.inbox_id)
    return;
  const open = columns.value.open;
  if (open.some(item => item.id === conversation.id)) return;
  open.unshift(conversation);
  lastUpdatedAt.value = new Date();
};

const onConversationUpdatedLive = conversation => {
  if (!conversation?.id) return;
  const fromStatus = STATUSES.find(status =>
    (columns.value[status] || []).some(item => item.id === conversation.id)
  );
  if (!fromStatus) {
    // Mudou fora do quadro (ex.: resolvida na lista de conversas): se
    // voltou para Aberto, cai na coluna sem esperar o Atualizar.
    onConversationCreatedLive(conversation);
    return;
  }
  if (conversation.status === fromStatus) {
    const index = columns.value[fromStatus].findIndex(
      item => item.id === conversation.id
    );
    if (index > -1) {
      columns.value[fromStatus][index] = {
        ...columns.value[fromStatus][index],
        ...conversation,
      };
    }
    return;
  }
  columns.value[fromStatus] = columns.value[fromStatus].filter(
    item => item.id !== conversation.id
  );
  if (STATUSES.includes(conversation.status)) {
    columns.value[conversation.status].unshift({
      ...conversation,
      status: conversation.status,
    });
  }
  lastUpdatedAt.value = new Date();
};

const unsubscribeStore = store.subscribe(mutation => {
  if (mutation.type === 'ADD_CONVERSATION') {
    onConversationCreatedLive(mutation.payload);
  }
  if (mutation.type === 'UPDATE_CONVERSATION') {
    onConversationUpdatedLive(mutation.payload);
  }
});

// Cobertura para os casos em que a store não commita a conversa nova: a
// ação addConversation só commita se o filtro de caixa da lista de
// conversas bater. O conector ActionCable também emite
// 'fetch_conversation_stats' em toda criação/mudança de status (o mesmo
// evento que a ChatList escuta), então recarregamos a coluna Aberto com
// debounce, pela mesma API de lista. Nada de endpoint novo.
let openReloadTimer = null;
const scheduleOpenReload = () => {
  if (openReloadTimer) return;
  openReloadTimer = setTimeout(() => {
    openReloadTimer = null;
    loadOpenColumn();
  }, 1500);
};

useEmitter('fetch_conversation_stats', scheduleOpenReload);
useEmitter(BUS_EVENTS.WEBSOCKET_RECONNECT_COMPLETED, loadBoard);

onMounted(async () => {
  resetBulkActions();
  if (!inboxes.value?.length) store.dispatch('inboxes/get').catch(() => {});
  store.dispatch('agents/get').catch(() => {});
  store.dispatch('teams/get').catch(() => {});
  store.dispatch('labels/get').catch(() => {});
  await loadBoard();
});

onUnmounted(() => {
  unsubscribeStore();
  resetBulkActions();
  if (openReloadTimer) clearTimeout(openReloadTimer);
});

const onRefresh = () => loadBoard();

const onToggleSelect = conversation => {
  if (isConversationSelected(conversation.id)) {
    deSelectConversation(conversation.id, conversation.inbox_id);
  } else {
    selectConversation(conversation.id, conversation.inbox_id);
  }
};

const onOpenConversation = conversation => {
  router.push({
    path: frontendURL(
      conversationUrl({ accountId: accountId.value, id: conversation.id })
    ),
  });
};

// Arrastar entre colunas muda o status pela mesma API da conversa:
// POST /api/v1/accounts/:id/conversations/:id/toggle_status
// (ConversationApi.toggleStatus). Em caso de erro, recarrega o quadro.
const onListChange = async (status, event) => {
  const change = event.added;
  if (!change?.element?.id) return;
  const conversationId = change.element.id;
  try {
    await ConversationApi.toggleStatus({ conversationId, status });
    const moved = columns.value[status].find(item => item.id === conversationId);
    if (moved) moved.status = status;
    lastUpdatedAt.value = new Date();
  } catch (error) {
    useAlert(t('KANBAN.CONVERSATION_KANBAN_MOVE_ERROR'));
    await loadBoard();
  }
};

const afterBulk = async action => {
  await action();
  await loadBoard();
};

const onBulkUpdate = status => afterBulk(() => onUpdateConversations(status));
const onBulkAssignAgent = agent =>
  afterBulk(() => onAssignAgent(agent));
const onBulkAssignLabels = labels =>
  afterBulk(() => onAssignLabels(labels));
const onBulkRemoveLabels = labels =>
  afterBulk(() => onRemoveLabels(labels));
const onBulkAssignTeam = team =>
  afterBulk(() => onAssignTeamsForBulk(team));
</script>

<template>
  <div class="flex h-full flex-col gap-4 overflow-hidden p-4">
    <div class="flex flex-wrap items-center gap-2">
      <h1 class="mr-1 text-xl font-semibold text-slate-900 dark:text-white">
        {{ t('KANBAN.CONVERSATION_KANBAN') }}
      </h1>
      <span
        class="rounded-full bg-violet-100 px-2 py-0.5 text-xs font-medium text-violet-700 dark:bg-violet-900 dark:text-violet-200"
      >
        {{ totalCount }}
      </span>
      <select
        v-model="inboxFilter"
        class="rounded-lg border border-slate-300 bg-white px-2 py-2 text-sm dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
        @change="loadBoard"
      >
        <option value="">{{ t('KANBAN.CONVERSATION_KANBAN_ALL_INBOXES') }}</option>
        <option
          v-for="inbox in inboxes"
          :key="inbox.id"
          :value="inbox.id"
        >
          {{ inbox.name }}
        </option>
      </select>
      <button
        v-if="!showSearch"
        type="button"
        :title="t('KANBAN.CONVERSATION_KANBAN_SEARCH')"
        class="rounded-lg border border-slate-300 bg-white p-2 text-slate-500 hover:bg-slate-50 dark:border-slate-600 dark:bg-slate-800 dark:text-slate-300 dark:hover:bg-slate-700"
        @click="onShowSearch"
      >
        <span class="i-lucide-search size-4" />
      </button>
      <div v-else class="flex items-center gap-1">
        <input
          ref="searchInput"
          v-model="searchQuery"
          type="text"
          :placeholder="t('KANBAN.CONVERSATION_KANBAN_SEARCH')"
          class="w-48 rounded-lg border border-slate-300 bg-white px-2 py-2 text-sm dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
          @keyup.esc="onHideSearch"
        />
        <button
          type="button"
          :title="t('KANBAN.CONVERSATION_KANBAN_SEARCH_CLOSE')"
          class="rounded-lg p-2 text-slate-500 hover:bg-slate-100 dark:text-slate-300 dark:hover:bg-slate-700"
          @click="onHideSearch"
        >
          <span class="i-lucide-x size-4" />
        </button>
      </div>
      <span
        v-if="lastUpdatedLabel"
        class="text-xs text-slate-400 dark:text-slate-500"
      >
        {{ lastUpdatedLabel }}
      </span>
      <button
        type="button"
        :disabled="isLoading"
        class="ml-auto rounded-lg bg-woot-500 px-3 py-2 text-sm font-medium text-white hover:bg-woot-600 disabled:opacity-50"
        @click="onRefresh"
      >
        {{ t('KANBAN.CONVERSATION_KANBAN_REFRESH') }}
      </button>
    </div>

    <div
      v-if="selectedConversations.length > 0"
      class="flex flex-wrap items-center gap-2 rounded-xl border border-violet-200 bg-violet-50 px-3 py-2 dark:border-violet-800 dark:bg-violet-950/40"
    >
      <span class="text-sm font-medium text-violet-800 dark:text-violet-200">
        {{
          t('KANBAN.CONVERSATION_KANBAN_SELECTED', {
            count: selectedConversations.length,
          })
        }}
      </span>
      <button
        type="button"
        class="text-sm font-medium text-violet-600 underline dark:text-violet-300"
        @click="resetBulkActions"
      >
        {{ t('KANBAN.CONVERSATION_KANBAN_CLEAR_SELECTION') }}
      </button>
      <div class="flex flex-wrap items-center gap-2">
        <BulkLabelActions @assign="onBulkAssignLabels" />
        <BulkLabelActions
          action="remove"
          :applied-labels="appliedLabelsForSelection"
          @remove="onBulkRemoveLabels"
        />
        <BulkUpdateActions @update="onBulkUpdate" />
        <BulkAgentActions
          :selected-inboxes="selectedInboxes"
          :conversation-count="selectedConversations.length"
          @select="onBulkAssignAgent"
        />
        <BulkTeamActions
          :conversation-count="selectedConversations.length"
          @select="onBulkAssignTeam"
        />
      </div>
    </div>

    <div
      v-if="isLoading"
      class="flex flex-1 items-center justify-center"
    >
      <Spinner />
    </div>
    <div v-else class="flex min-h-0 flex-1 gap-4 overflow-x-auto pb-2">
      <section
        v-for="status in STATUSES"
        :key="status"
        class="flex w-80 shrink-0 flex-col rounded-xl border"
        :class="columnStyle[status].column"
      >
        <header
          class="rounded-t-xl border-t-4 px-3 py-2.5"
          :class="[columnStyle[status].header, columnStyle[status].bar]"
        >
          <div class="flex items-center justify-between gap-2">
            <h2 class="text-sm font-semibold">
              {{ t(`KANBAN.CONVERSATION_KANBAN_${status.toUpperCase()}`) }}
            </h2>
            <span
              class="rounded-full px-2 py-0.5 text-xs font-semibold"
              :class="columnStyle[status].badge"
            >
              {{ displayedConversations(status).length }}
            </span>
          </div>
        </header>
        <Draggable
          :list="displayedConversations(status)"
          group="conversation-kanban"
          item-key="id"
          :disabled="isSearching"
          :delay="200"
          :delay-on-touch-only="true"
          class="flex min-h-24 flex-1 flex-col gap-2 overflow-y-auto p-2"
          @change="onListChange(status, $event)"
          @scroll="onColumnScroll(status, $event)"
        >
          <template #item="{ element: conversation }">
            <ConversationKanbanCard
              :conversation="conversation"
              :inbox="inboxById(conversation.inbox_id)"
              :account-labels="accountLabels"
              :selected="isConversationSelected(conversation.id)"
              @open="onOpenConversation"
              @toggle-select="onToggleSelect"
            />
          </template>
        </Draggable>
        <div
          v-if="loadingMoreByStatus[status]"
          class="flex items-center justify-center gap-2 px-3 pb-3 text-xs text-slate-400 dark:text-slate-500"
        >
          <Spinner :size="14" />
          {{ t('KANBAN.CONVERSATION_KANBAN_LOADING_MORE') }}
        </div>
        <p
          v-if="displayedConversations(status).length === 0"
          class="px-3 pb-3 text-center text-sm text-slate-400 dark:text-slate-500"
        >
          {{ t('KANBAN.CONVERSATION_KANBAN_EMPTY') }}
        </p>
      </section>
    </div>
  </div>
</template>
