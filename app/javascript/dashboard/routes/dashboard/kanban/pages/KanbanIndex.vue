<script setup>
import { ref, computed, onMounted } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore } from 'vuex';
import { useRoute } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import KanbanBoard from '../components/KanbanBoard.vue';
import DealModal from '../components/DealModal.vue';
import PipelineModal from '../components/PipelineModal.vue';

const { t } = useI18n();
const store = useStore();
const route = useRoute();

const pipelines = computed(() => store.getters['kanban/getPipelines']);
const uiFlags = computed(() => store.getters['kanban/getUIFlags']);
const selectedPipelineId = ref(null);
const stages = computed(() =>
  selectedPipelineId.value
    ? store.getters['kanban/getStages'](selectedPipelineId.value)
    : []
);
const dealsByStage = stageId =>
  store.getters['kanban/getDealsByStage'](stageId);

const showDealModal = ref(false);
const showPipelineModal = ref(false);
const selectedDeal = ref(null);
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
    selectedDeal.value = null;
    showDealModal.value = true;
  }
};

onMounted(init);

const openNewDeal = () => {
  selectedDeal.value = null;
  prefilledContactId.value = null;
  prefilledConversationId.value = null;
  showDealModal.value = true;
};

const openDeal = deal => {
  selectedDeal.value = deal;
  prefilledContactId.value = null;
  prefilledConversationId.value = null;
  showDealModal.value = true;
};

const onDealSaved = async () => {
  showDealModal.value = false;
  selectedDeal.value = null;
  await store.dispatch('kanban/getPipelines');
  await loadBoard(selectedPipelineId.value);
};

const onPipelineSaved = async pipeline => {
  showPipelineModal.value = false;
  await store.dispatch('kanban/getPipelines');
  await loadBoard(pipeline.id);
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
</script>

<template>
  <div class="flex h-full flex-col gap-4 overflow-hidden p-4">
    <div class="flex flex-wrap items-center justify-between gap-3">
      <h1 class="text-xl font-semibold text-slate-900">
        {{ t('KANBAN.TITLE') }}
      </h1>
      <div class="flex flex-wrap items-center gap-2">
        <select
          v-if="pipelines.length > 0"
          v-model="selectedPipelineId"
          class="rounded-lg border border-slate-300 px-2 py-2 text-sm"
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
          type="button"
          class="rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm font-medium text-slate-700 hover:bg-slate-50"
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
      <p class="text-sm text-slate-500">{{ t('KANBAN.NO_PIPELINES') }}</p>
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
      <p class="text-sm text-slate-500">{{ t('KANBAN.EMPTY_PIPELINE') }}</p>
    </div>
    <KanbanBoard
      v-else
      :stages="stages"
      :deals-by-stage="dealsByStage"
      @move-deal="onMoveDeal"
      @select-deal="openDeal"
      @mark-as-won="onMarkAsWon"
      @request-lost="onRequestLost"
      @request-delete="onRequestDelete"
      @add-stage="onAddStage"
      @rename-stage="onRenameStage"
      @delete-stage="onDeleteStage"
    />
    <Dialog
      ref="confirmDialogRef"
      type="alert"
      :title="confirmTitle"
      :description="confirmDescription"
      :confirm-button-label="t('KANBAN.DELETE')"
      @confirm="onConfirmDialog"
    />
    <DealModal
      v-if="showDealModal"
      :deal="selectedDeal"
      :stages="stages"
      :pipeline-id="selectedPipelineId"
      :prefilled-contact-id="prefilledContactId"
      :prefilled-conversation-id="prefilledConversationId"
      @close="showDealModal = false"
      @saved="onDealSaved"
    />
    <PipelineModal
      v-if="showPipelineModal"
      @close="showPipelineModal = false"
      @saved="onPipelineSaved"
    />
  </div>
</template>
