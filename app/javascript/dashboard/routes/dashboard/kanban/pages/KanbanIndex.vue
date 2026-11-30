<script setup>
import { ref, computed, onMounted } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore } from 'vuex';
import { useRoute } from 'vue-router';
import { useAccount } from 'dashboard/composables/useAccount';
import { useMapGetter } from 'dashboard/composables/store';
import { useAlert } from 'dashboard/composables';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import DealsAPI from 'dashboard/api/deals';
import KanbanBoard from '../components/KanbanBoard.vue';
import DealList from '../components/DealList.vue';
import DealModal from '../components/DealModal.vue';
import DealDrawer from '../components/DealDrawer.vue';
import DealImportModal from '../components/DealImportModal.vue';
import PipelineModal from '../components/PipelineModal.vue';
import PipelineSettingsModal from '../components/PipelineSettingsModal.vue';
import StageAutomationModal from '../components/StageAutomationModal.vue';

const { t } = useI18n();
const store = useStore();
const route = useRoute();
const { accountId } = useAccount();
const currentUser = useMapGetter('getCurrentUser');

const isAdministrator = computed(
  () =>
    currentUser.value?.accounts?.find(
      account => account.id === accountId.value
    )?.role === 'administrator'
);

const pipelines = computed(() => store.getters['kanban/getPipelines']);
const uiFlags = computed(() => store.getters['kanban/getUIFlags']);
const selectedPipelineId = ref(null);
const selectedPipeline = computed(() =>
  selectedPipelineId.value
    ? store.getters['kanban/getPipelineById'](selectedPipelineId.value)
    : null
);
const cardDisplay = computed(() => selectedPipeline.value?.card_display || {});
const customFieldDefinitions = computed(() =>
  selectedPipelineId.value
    ? store.getters['kanban/getCustomFieldDefinitions'](
        selectedPipelineId.value
      )
    : []
);
const stages = computed(() =>
  selectedPipelineId.value
    ? store.getters['kanban/getStages'](selectedPipelineId.value)
    : []
);
const dealsByStage = stageId =>
  store.getters['kanban/getDealsByStage'](stageId);

// Visão em lista: todos os negócios do funil, na ordem das etapas, com
// filtro de status feito na tela (o quadro já carrega o funil inteiro).
const view = ref('kanban');
const statusFilter = ref('');
const listDeals = computed(() => {
  const all = stages.value.flatMap(stage => dealsByStage(stage.id));
  if (!statusFilter.value) return all;
  return all.filter(deal => deal.status === statusFilter.value);
});

const viewButtonClass = target =>
  view.value === target
    ? 'bg-woot-500 px-3 py-2 text-sm font-medium text-white'
    : 'bg-white px-3 py-2 text-sm font-medium text-slate-700 hover:bg-slate-50 dark:bg-slate-800 dark:text-slate-200 dark:hover:bg-slate-700';

const showDealModal = ref(false);
const showDealDrawer = ref(false);
const showImportModal = ref(false);
const drawerDealId = ref(null);
const drawerInitialSection = ref(null);
const showPipelineModal = ref(false);
const showSettingsModal = ref(false);
const settingsInitialSection = ref('general');
const showStageAutomationModal = ref(false);
const automationStage = ref(null);
const prefilledContactId = ref(null);
const prefilledConversationId = ref(null);
const confirmDialogRef = ref(null);
const confirmAction = ref(null);
const confirmTitle = ref('');
const confirmDescription = ref('');

const loadBoard = async pipelineId => {
  if (!pipelineId) return;
  await store.dispatch('kanban/getBoard', pipelineId);
};

const init = async () => {
  const loaded = await store.dispatch('kanban/getPipelines');
  const firstPipeline = loaded[0];
  if (!firstPipeline) return;
  const pipelineId = Number(route.query.pipeline_id) || firstPipeline.id;
  selectedPipelineId.value = pipelineId;
  await loadBoard(pipelineId);
  if (route.query.conversation_id || route.query.contact_id) {
    prefilledConversationId.value = route.query.conversation_id || null;
    prefilledContactId.value = route.query.contact_id || null;
    showDealModal.value = true;
  }
};

onMounted(init);

const openNewDeal = () => {
  prefilledContactId.value = null;
  prefilledConversationId.value = null;
  showDealModal.value = true;
};

const openPipelineSettings = section => {
  settingsInitialSection.value = section;
  showSettingsModal.value = true;
};

// Clicar no card abre a gaveta lateral; o modal só cria negócio novo.
const openDeal = deal => {
  drawerDealId.value = deal.id;
  drawerInitialSection.value = null;
  showDealDrawer.value = true;
};

// Clicar no relógio da tarefa abre a gaveta já na seção de tarefas.
const openDealAtTasks = deal => {
  drawerDealId.value = deal.id;
  drawerInitialSection.value = 'tasks';
  showDealDrawer.value = true;
};

const onDealSaved = async () => {
  showDealModal.value = false;
  await store.dispatch('kanban/getPipelines');
  await loadBoard(selectedPipelineId.value);
};

const onDrawerSaved = async () => {
  await store.dispatch('kanban/getPipelines');
  await loadBoard(selectedPipelineId.value);
};

const onDrawerClose = () => {
  showDealDrawer.value = false;
  drawerDealId.value = null;
  drawerInitialSection.value = null;
};

const onPipelineSaved = async pipeline => {
  showPipelineModal.value = false;
  await store.dispatch('kanban/getPipelines');
  await loadBoard(pipeline.id);
};

const onPipelineDeleted = async () => {
  showSettingsModal.value = false;
  const loaded = await store.dispatch('kanban/getPipelines');
  const firstPipeline = loaded[0];
  selectedPipelineId.value = firstPipeline ? firstPipeline.id : null;
  await loadBoard(selectedPipelineId.value);
};

const onMoveDeal = async ({ id, stageId, position }) => {
  try {
    await store.dispatch('kanban/moveDeal', { id, stageId, position });
    await store.dispatch('kanban/getPipelines');
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
    await loadBoard(selectedPipelineId.value);
  }
};

const onMarkAsWon = async dealId => {
  try {
    await store.dispatch('kanban/markDealAsWon', dealId);
    await store.dispatch('kanban/getPipelines');
    await loadBoard(selectedPipelineId.value);
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
    await loadBoard(selectedPipelineId.value);
  }
};

const askConfirm = ({ title, description, action }) => {
  confirmTitle.value = title;
  confirmDescription.value = description;
  confirmAction.value = action;
  confirmDialogRef.value?.open?.();
};

const onConfirmDialog = async () => {
  const action = confirmAction.value;
  confirmAction.value = null;
  if (!action) return;
  try {
    await action();
    await store.dispatch('kanban/getPipelines');
    await loadBoard(selectedPipelineId.value);
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
    await loadBoard(selectedPipelineId.value);
  }
};

const onRequestLost = dealId => {
  const deal = store.getters['kanban/getDealById'](dealId);
  if (deal?.id) openDeal(deal);
};

const onRequestDelete = dealId => {
  askConfirm({
    title: t('KANBAN.DELETE_DEAL'),
    description: t('KANBAN.DELETE_DEAL_CONFIRM'),
    action: () => store.dispatch('kanban/deleteDeal', dealId),
  });
};

const onAddStage = async name => {
  try {
    await store.dispatch('kanban/createStage', {
      pipeline_id: selectedPipelineId.value,
      name,
    });
    await store.dispatch('kanban/getPipelines');
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  }
};

const onRenameStage = async ({ id, name }) => {
  try {
    await store.dispatch('kanban/updateStage', { id, name });
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  }
};

const onDeleteStage = stage => {
  askConfirm({
    title: stage.name,
    description: t('KANBAN.DELETE_STAGE_CONFIRM'),
    action: () => store.dispatch('kanban/deleteStage', stage.id),
  });
};

// Flag verde no cabeçalho da coluna: liga/desliga a mensagem ao mover na
// hora, sem abrir modal.
const onToggleStageAutomation = async stage => {
  try {
    await store.dispatch('kanban/updateStage', {
      id: stage.id,
      stage_automation_attributes: {
        move_enabled: !stage.stage_automation?.move_enabled,
      },
    });
    await store.dispatch('kanban/getPipelines');
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  }
};

const openStageAutomation = stage => {
  automationStage.value = stage;
  showStageAutomationModal.value = true;
};

const onStageAutomationSaved = async () => {
  showStageAutomationModal.value = false;
  automationStage.value = null;
  await store.dispatch('kanban/getPipelines');
};

// Exporta pelo backend para trazer todos os negócios do funil, não só os
// carregados na tela. O nome do arquivo vem do servidor.
const downloadBlob = (blob, filename) => {
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = filename;
  link.click();
  URL.revokeObjectURL(url);
};

const onExport = async () => {
  try {
    const response = await DealsAPI.exportCsv(
      selectedPipelineId.value,
      statusFilter.value || undefined
    );
    const disposition = response.headers?.['content-disposition'] || '';
    const match = disposition.match(/filename="?([^";]+)"?/);
    downloadBlob(response.data, match?.[1] || 'negocios.csv');
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  }
};

const onDealsImported = async () => {
  await store.dispatch('kanban/getPipelines');
  await loadBoard(selectedPipelineId.value);
};
</script>

<template>
  <div class="flex h-full flex-col gap-4 overflow-hidden p-4">
    <div class="flex flex-wrap items-center justify-between gap-3">
      <h1 class="text-xl font-semibold text-slate-900 dark:text-white">
        {{ t('KANBAN.TITLE') }}
      </h1>
      <div class="flex flex-wrap items-center gap-2">
        <div
          v-if="selectedPipelineId"
          class="flex overflow-hidden rounded-lg border border-slate-300 dark:border-slate-600"
        >
          <button
            type="button"
            :class="viewButtonClass('kanban')"
            @click="view = 'kanban'"
          >
            {{ t('KANBAN.TITLE') }}
          </button>
          <button
            type="button"
            :class="viewButtonClass('list')"
            @click="view = 'list'"
          >
            {{ t('KANBAN.VIEW_LIST') }}
          </button>
        </div>
        <select
          v-if="view === 'list' && selectedPipelineId"
          v-model="statusFilter"
          class="rounded-lg border border-slate-300 px-2 py-2 text-sm bg-white dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
        >
          <option value="">{{ t('KANBAN.STATUS_ALL') }}</option>
          <option value="open">{{ t('KANBAN.STATUS_OPEN') }}</option>
          <option value="won">{{ t('KANBAN.STATUS_WON') }}</option>
          <option value="lost">{{ t('KANBAN.STATUS_LOST') }}</option>
        </select>
        <button
          v-if="selectedPipelineId"
          type="button"
          class="rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm font-medium text-slate-700 hover:bg-slate-50 dark:border-slate-600 dark:bg-slate-800 dark:text-slate-200 dark:hover:bg-slate-700"
          @click="onExport"
        >
          {{ t('KANBAN.EXPORT_CSV') }}
        </button>
        <button
          v-if="selectedPipelineId"
          type="button"
          class="rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm font-medium text-slate-700 hover:bg-slate-50 dark:border-slate-600 dark:bg-slate-800 dark:text-slate-200 dark:hover:bg-slate-700"
          @click="showImportModal = true"
        >
          {{ t('KANBAN.IMPORT_CSV') }}
        </button>
        <select
          v-if="pipelines.length > 0"
          v-model="selectedPipelineId"
          class="rounded-lg border border-slate-300 px-2 py-2 text-sm bg-white dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
          @change="loadBoard(selectedPipelineId)"
        >
          <option
            v-for="pipeline in pipelines"
            :key="pipeline.id"
            :value="pipeline.id"
          >
            {{ pipeline.name }}
          </option>
        </select>
        <button
          v-if="isAdministrator && selectedPipelineId"
          type="button"
          class="rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm font-medium text-slate-700 hover:bg-slate-50 dark:border-slate-600 dark:bg-slate-800 dark:text-slate-200 dark:hover:bg-slate-700"
          @click="openPipelineSettings('custom-fields')"
        >
          {{ t('KANBAN.CUSTOM_FIELDS') }}
        </button>
        <button
          v-if="isAdministrator && selectedPipelineId"
          type="button"
          class="rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm font-medium text-slate-700 hover:bg-slate-50 dark:border-slate-600 dark:bg-slate-800 dark:text-slate-200 dark:hover:bg-slate-700"
          :title="t('KANBAN.PIPELINE_SETTINGS')"
          @click="openPipelineSettings('general')"
        >
          <span class="i-lucide-settings text-base" />
        </button>
        <button
          type="button"
          class="rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm font-medium text-slate-700 hover:bg-slate-50 dark:border-slate-600 dark:bg-slate-800 dark:text-slate-200 dark:hover:bg-slate-700"
          @click="showPipelineModal = true"
        >
          {{ t('KANBAN.NEW_PIPELINE') }}
        </button>
        <button
          type="button"
          :disabled="!selectedPipelineId"
          class="rounded-lg bg-woot-500 px-3 py-2 text-sm font-medium text-white hover:bg-woot-600 disabled:opacity-50"
          @click="openNewDeal"
        >
          {{ t('KANBAN.NEW_DEAL') }}
        </button>
      </div>
    </div>
    <div
      v-if="uiFlags.isFetching || uiFlags.isFetchingBoard"
      class="flex flex-1 items-center justify-center"
    >
      <Spinner />
    </div>
    <div
      v-else-if="pipelines.length === 0"
      class="flex flex-1 flex-col items-center justify-center gap-3 text-center"
    >
      <p class="text-sm text-slate-500 dark:text-slate-400">{{ t('KANBAN.NO_PIPELINES') }}</p>
      <button
        type="button"
        class="rounded-lg bg-woot-500 px-3 py-2 text-sm font-medium text-white hover:bg-woot-600"
        @click="showPipelineModal = true"
      >
        {{ t('KANBAN.NEW_PIPELINE') }}
      </button>
    </div>
    <div
      v-else-if="stages.length === 0"
      class="flex flex-1 items-center justify-center"
    >
      <p class="text-sm text-slate-500 dark:text-slate-400">{{ t('KANBAN.EMPTY_PIPELINE') }}</p>
    </div>
    <DealList
      v-else-if="view === 'list'"
      :deals="listDeals"
      :stages="stages"
      @select-deal="openDeal"
    />
    <KanbanBoard
      v-else
      :stages="stages"
      :deals-by-stage="dealsByStage"
      :card-display="cardDisplay"
      :custom-field-definitions="customFieldDefinitions"
      @move-deal="onMoveDeal"
      @select-deal="openDeal"
      @open-tasks="openDealAtTasks"
      @mark-as-won="onMarkAsWon"
      @request-lost="onRequestLost"
      @request-delete="onRequestDelete"
      @add-stage="onAddStage"
      @rename-stage="onRenameStage"
      @delete-stage="onDeleteStage"
      @open-stage-automation="openStageAutomation"
      @toggle-stage-automation="onToggleStageAutomation"
    />
    <Dialog
      ref="confirmDialogRef"
      type="alert"
      :title="confirmTitle"
      :description="confirmDescription"
      :confirm-button-label="t('KANBAN.DELETE')"
      @confirm="onConfirmDialog"
    />
    <DealImportModal
      v-if="showImportModal"
      :pipelines="pipelines"
      :pipeline-id="selectedPipelineId"
      @close="showImportModal = false"
      @imported="onDealsImported"
    />
    <DealModal
      v-if="showDealModal"
      :stages="stages"
      :pipeline-id="selectedPipelineId"
      :custom-field-definitions="customFieldDefinitions"
      :prefilled-contact-id="prefilledContactId"
      :prefilled-conversation-id="prefilledConversationId"
      @close="showDealModal = false"
      @saved="onDealSaved"
    />
    <DealDrawer
      v-if="showDealDrawer && drawerDealId"
      :deal-id="drawerDealId"
      :stages="stages"
      :pipeline-id="selectedPipelineId"
      :custom-field-definitions="customFieldDefinitions"
      :initial-section="drawerInitialSection"
      @close="onDrawerClose"
      @saved="onDrawerSaved"
    />
    <PipelineModal
      v-if="showPipelineModal"
      @close="showPipelineModal = false"
      @saved="onPipelineSaved"
    />
    <PipelineSettingsModal
      v-if="showSettingsModal && selectedPipeline"
      :pipeline="selectedPipeline"
      :stages="stages"
      :initial-section="settingsInitialSection"
      @close="showSettingsModal = false"
      @deleted="onPipelineDeleted"
    />
    <StageAutomationModal
      v-if="showStageAutomationModal && automationStage"
      :stage="automationStage"
      :custom-field-definitions="customFieldDefinitions"
      @close="showStageAutomationModal = false"
      @saved="onStageAutomationSaved"
    />
  </div>
</template>
