<script setup>
import { ref, computed, onMounted, watch, nextTick } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Input from 'dashboard/components-next/input/Input.vue';

const props = defineProps({
  pipeline: {
    type: Object,
    required: true,
  },
  stages: {
    type: Array,
    default: () => [],
  },
  // Seção para abrir rolada (ex.: 'custom-fields' quando vem do botão
  // "Campos personalizados" da página do Kanban).
  initialSection: {
    type: String,
    default: 'general',
  },
});

const emit = defineEmits(['close', 'deleted']);

const { t } = useI18n();
const store = useStore();
const dialogRef = ref(null);
const confirmDialogRef = ref(null);
const confirmTitle = ref('');
const confirmDescription = ref('');
const confirmAction = ref(null);

// Geral: renomear, reordenar etapas e excluir o funil.
const pipelineName = ref(props.pipeline.name || '');
const isSavingName = ref(false);
const isDeletingPipeline = ref(false);

const orderedStages = computed(() =>
  [...props.stages].sort((a, b) => a.position - b.position)
);
const openDealsCount = computed(() =>
  props.stages.reduce((sum, stage) => sum + (stage.open_deals || 0), 0)
);
const canDeletePipeline = computed(() => openDealsCount.value === 0);

// Campos personalizados do negócio.
const definitions = computed(() =>
  store.getters['kanban/getCustomFieldDefinitions'](props.pipeline.id)
);
const fieldForm = ref({
  id: null,
  name: '',
  field_type: 'text',
  optionsText: '',
});
const isSavingField = ref(false);
const customFieldsSectionRef = ref(null);

const fieldTypeOptions = [
  { value: 'text', label: t('KANBAN.CUSTOM_FIELD_TYPE_TEXT') },
  { value: 'number', label: t('KANBAN.CUSTOM_FIELD_TYPE_NUMBER') },
  { value: 'currency', label: t('KANBAN.CUSTOM_FIELD_TYPE_CURRENCY') },
  { value: 'date', label: t('KANBAN.CUSTOM_FIELD_TYPE_DATE') },
  { value: 'select', label: t('KANBAN.CUSTOM_FIELD_TYPE_SELECT') },
];

const fieldTypeLabel = type =>
  fieldTypeOptions.find(option => option.value === type)?.label || type;

// Exibição no card: tudo visível por padrão, só desliga o desmarcado.
const displayOptions = computed(() => [
  { key: 'amount', label: t('KANBAN.CARD_DISPLAY_AMOUNT') },
  { key: 'priority', label: t('KANBAN.CARD_DISPLAY_PRIORITY') },
  { key: 'next_task', label: t('KANBAN.CARD_DISPLAY_NEXT_TASK') },
  { key: 'assignee', label: t('KANBAN.CARD_DISPLAY_ASSIGNEE') },
  { key: 'contact', label: t('KANBAN.CARD_DISPLAY_CONTACT') },
  ...definitions.value.map(definition => ({
    key: `custom_field_${definition.id}`,
    label: definition.name,
  })),
]);
const cardDisplay = ref({});
const isSavingDisplay = ref(false);

const initCardDisplay = () => {
  const saved = props.pipeline.card_display || {};
  displayOptions.value.forEach(({ key }) => {
    if (cardDisplay.value[key] === undefined) {
      cardDisplay.value[key] = saved[key] !== false;
    }
  });
};

// O campo sempre aparece no negócio enquanto existir; no card, só quando
// a exibição dele não foi desmarcada (o rascunho do checkbox abaixo).
const isFieldVisibleOnCard = definition =>
  cardDisplay.value[`custom_field_${definition.id}`] !== false;

watch(displayOptions, initCardDisplay);

onMounted(() => {
  dialogRef.value?.open?.();
  initCardDisplay();
  if (props.initialSection === 'custom-fields') {
    nextTick(() =>
      customFieldsSectionRef.value?.scrollIntoView({ block: 'start' })
    );
  }
});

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
    confirmDialogRef.value?.close?.();
  } catch (error) {
    useAlert(error.message || t('KANBAN.API.ERROR'));
  }
};

const savePipelineName = async () => {
  const name = pipelineName.value.trim();
  if (!name || name === props.pipeline.name) return;
  isSavingName.value = true;
  try {
    await store.dispatch('kanban/updatePipeline', {
      id: props.pipeline.id,
      name,
    });
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  } finally {
    isSavingName.value = false;
  }
};

const moveStage = async (stage, direction) => {
  const index = orderedStages.value.findIndex(item => item.id === stage.id);
  const other = orderedStages.value[index + direction];
  if (!other) return;
  try {
    await store.dispatch('kanban/updateStage', {
      id: stage.id,
      position: other.position,
    });
    await store.dispatch('kanban/updateStage', {
      id: other.id,
      position: stage.position,
    });
    await store.dispatch('kanban/getPipelines');
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  }
};

const newStageName = ref('');
const isCreatingStage = ref(false);

const moveField = async (definition, direction) => {
  const index = definitions.value.findIndex(item => item.id === definition.id);
  const other = definitions.value[index + direction];
  if (!other) return;
  try {
    await store.dispatch('kanban/updateCustomFieldDefinition', {
      id: definition.id,
      position: other.position,
    });
    await store.dispatch('kanban/updateCustomFieldDefinition', {
      id: other.id,
      position: definition.position,
    });
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  }
};

const onAddStage = async () => {
  const name = newStageName.value.trim();
  if (!name) return;
  isCreatingStage.value = true;
  try {
    await store.dispatch('kanban/createStage', {
      pipeline_id: props.pipeline.id,
      name,
    });
    newStageName.value = '';
    await store.dispatch('kanban/getPipelines');
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  } finally {
    isCreatingStage.value = false;
  }
};

const onRequestDeletePipeline = () => {
  askConfirm({
    title: t('KANBAN.DELETE_PIPELINE'),
    description: t('KANBAN.DELETE_PIPELINE_CONFIRM'),
    action: async () => {
      isDeletingPipeline.value = true;
      try {
        await store.dispatch('kanban/deletePipeline', props.pipeline.id);
        dialogRef.value?.close?.();
        emit('deleted');
      } finally {
        isDeletingPipeline.value = false;
      }
    },
  });
};

const resetFieldForm = () => {
  fieldForm.value = { id: null, name: '', field_type: 'text', optionsText: '' };
};

const editField = definition => {
  fieldForm.value = {
    id: definition.id,
    name: definition.name,
    field_type: definition.field_type,
    optionsText: (definition.options || []).join(', '),
  };
};

const saveField = async () => {
  const name = fieldForm.value.name.trim();
  if (!name) {
    useAlert(t('KANBAN.API.ERROR'));
    return;
  }
  const options =
    fieldForm.value.field_type === 'select'
      ? fieldForm.value.optionsText
          .split(',')
          .map(option => option.trim())
          .filter(Boolean)
      : [];
  if (fieldForm.value.field_type === 'select' && options.length === 0) {
    useAlert(t('KANBAN.API.ERROR'));
    return;
  }
  isSavingField.value = true;
  try {
    if (fieldForm.value.id) {
      await store.dispatch('kanban/updateCustomFieldDefinition', {
        id: fieldForm.value.id,
        name,
        field_type: fieldForm.value.field_type,
        options,
      });
    } else {
      await store.dispatch('kanban/createCustomFieldDefinition', {
        name,
        field_type: fieldForm.value.field_type,
        pipeline_id: props.pipeline.id,
        options,
      });
    }
    resetFieldForm();
  } catch (error) {
    const message = error.message || '';
    useAlert(
      message.includes('already been taken')
        ? t('KANBAN.CUSTOM_FIELD_NAME_TAKEN')
        : message || t('KANBAN.API.ERROR')
    );
  } finally {
    isSavingField.value = false;
  }
};

const onRequestDeleteField = definition => {
  askConfirm({
    title: definition.name,
    description: t('KANBAN.DELETE_CUSTOM_FIELD_CONFIRM'),
    action: () =>
      store.dispatch(
        'kanban/deleteCustomFieldDefinition',
        definition.id
      ),
  });
};

const saveCardDisplay = async () => {
  // Descarta chaves de campos que já não existem no funil.
  const cleanDisplay = {};
  displayOptions.value.forEach(({ key }) => {
    cleanDisplay[key] = cardDisplay.value[key] !== false;
  });
  isSavingDisplay.value = true;
  try {
    await store.dispatch('kanban/updatePipeline', {
      id: props.pipeline.id,
      card_display: cleanDisplay,
    });
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  } finally {
    isSavingDisplay.value = false;
  }
};
</script>

<template>
  <Dialog
    ref="dialogRef"
    type="edit"
    width="2xl"
    :overflow-y-auto="true"
    :title="t('KANBAN.PIPELINE_SETTINGS')"
    :show-confirm-button="false"
    @close="$emit('close')"
  >
    <div class="flex flex-col gap-6 max-h-[70dvh] overflow-y-auto pr-1">
      <section class="flex flex-col gap-3">
        <h3 class="text-sm font-semibold text-slate-800 dark:text-slate-100">
          {{ t('KANBAN.GENERAL') }}
        </h3>
        <div class="flex items-end gap-2">
          <Input
            v-model="pipelineName"
            class="flex-1"
            :label="t('KANBAN.PIPELINE_NAME')"
          />
          <button
            type="button"
            :disabled="isSavingName"
            class="shrink-0 rounded-lg bg-woot-500 px-3 py-2 text-sm font-medium text-white hover:bg-woot-600 disabled:opacity-50"
            @click="savePipelineName"
          >
            {{ t('KANBAN.SAVE') }}
          </button>
        </div>
        <div>
          <p class="mb-2 text-sm font-medium text-slate-700 dark:text-slate-200">
            {{ t('KANBAN.STAGES_ORDER') }}
          </p>
          <ul class="flex flex-col gap-1">
            <li
              v-for="(stage, index) in orderedStages"
              :key="stage.id"
              class="flex items-center justify-between gap-2 rounded-lg bg-slate-50 px-3 py-2 text-sm dark:bg-slate-800"
            >
              <span>{{ stage.name }}</span>
              <span class="flex shrink-0 gap-1">
                <button
                  type="button"
                  :disabled="index === 0"
                  class="rounded px-2 py-1 text-xs font-medium text-slate-600 hover:bg-slate-200 disabled:opacity-30 dark:text-slate-300 dark:hover:bg-slate-700"
                  :title="t('KANBAN.MOVE_UP')"
                  @click="moveStage(stage, -1)"
                >
                  ↑
                </button>
                <button
                  type="button"
                  :disabled="index === orderedStages.length - 1"
                  class="rounded px-2 py-1 text-xs font-medium text-slate-600 hover:bg-slate-200 disabled:opacity-30 dark:text-slate-300 dark:hover:bg-slate-700"
                  :title="t('KANBAN.MOVE_DOWN')"
                  @click="moveStage(stage, 1)"
                >
                  ↓
                </button>
              </span>
            </li>
          </ul>
          <div class="mt-2 flex gap-2">
            <input
              v-model="newStageName"
              type="text"
              class="min-w-0 flex-1 rounded border border-slate-300 bg-white px-2 py-1.5 text-sm dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
              :placeholder="t('KANBAN.NEW_STAGE')"
              @keyup.enter="onAddStage"
            />
            <button
              type="button"
              :disabled="isCreatingStage"
              class="shrink-0 rounded-lg bg-woot-500 px-3 py-1.5 text-sm font-medium text-white hover:bg-woot-600 disabled:opacity-50"
              @click="onAddStage"
            >
              {{ t('KANBAN.ADD_STAGE') }}
            </button>
          </div>
        </div>
        <div>
          <button
            type="button"
            :disabled="!canDeletePipeline || isDeletingPipeline"
            class="rounded-lg border border-red-300 px-3 py-2 text-sm font-medium text-red-600 hover:bg-red-50 disabled:opacity-50 dark:border-red-700 dark:text-red-400 dark:hover:bg-red-900/30"
            @click="onRequestDeletePipeline"
          >
            {{ t('KANBAN.DELETE_PIPELINE') }}
          </button>
          <p v-if="!canDeletePipeline" class="mt-1 text-xs text-slate-500 dark:text-slate-400">
            {{ t('KANBAN.DELETE_PIPELINE_BLOCKED') }}
          </p>
        </div>
      </section>

      <section
        ref="customFieldsSectionRef"
        class="flex flex-col gap-3 border-t border-slate-200 pt-4 dark:border-slate-700"
      >
        <h3 class="text-sm font-semibold text-slate-800 dark:text-slate-100">
          {{ t('KANBAN.CUSTOM_FIELDS') }}
        </h3>
        <ul v-if="definitions.length > 0" class="flex flex-col gap-1">
          <li
            v-for="(definition, index) in definitions"
            :key="definition.id"
            class="flex items-center justify-between gap-2 rounded-lg bg-slate-50 px-3 py-2 text-sm dark:bg-slate-800"
          >
            <span class="flex min-w-0 flex-wrap items-center gap-1">
              <span class="truncate">{{ definition.name }}</span>
              <span class="shrink-0 text-xs text-slate-500 dark:text-slate-400">
                · {{ fieldTypeLabel(definition.field_type) }}
              </span>
              <span
                class="shrink-0 rounded-full bg-blue-100 px-2 py-0.5 text-xs font-medium uppercase text-blue-800 dark:bg-blue-900/60 dark:text-blue-200"
              >
                {{ t('KANBAN.CUSTOM_FIELD_SHOW_IN_DEAL') }}
              </span>
              <span
                v-if="isFieldVisibleOnCard(definition)"
                class="shrink-0 rounded-full bg-green-100 px-2 py-0.5 text-xs font-medium uppercase text-green-800 dark:bg-green-900/60 dark:text-green-200"
              >
                {{ t('KANBAN.CUSTOM_FIELD_SHOW_IN_CARD') }}
              </span>
            </span>
            <span class="flex shrink-0 items-center gap-1">
              <button
                type="button"
                :disabled="index === 0"
                class="rounded px-2 py-1 text-xs font-medium text-slate-600 hover:bg-slate-200 disabled:opacity-30 dark:text-slate-300 dark:hover:bg-slate-700"
                :title="t('KANBAN.MOVE_UP')"
                @click="moveField(definition, -1)"
              >
                ↑
              </button>
              <button
                type="button"
                :disabled="index === definitions.length - 1"
                class="rounded px-2 py-1 text-xs font-medium text-slate-600 hover:bg-slate-200 disabled:opacity-30 dark:text-slate-300 dark:hover:bg-slate-700"
                :title="t('KANBAN.MOVE_DOWN')"
                @click="moveField(definition, 1)"
              >
                ↓
              </button>
              <button
                type="button"
                class="text-xs font-medium text-woot-500 hover:underline"
                @click="editField(definition)"
              >
                {{ t('KANBAN.EDIT') }}
              </button>
              <button
                type="button"
                class="text-xs font-medium text-red-600 hover:underline"
                @click="onRequestDeleteField(definition)"
              >
                {{ t('KANBAN.DELETE') }}
              </button>
            </span>
          </li>
        </ul>
        <p v-else class="text-sm text-slate-400 dark:text-slate-500">
          {{ t('KANBAN.NO_CUSTOM_FIELDS') }}
        </p>
        <div class="flex flex-col gap-2 rounded-lg border border-slate-200 p-3 dark:border-slate-700">
          <Input
            v-model="fieldForm.name"
            :label="t('KANBAN.CUSTOM_FIELD_NAME')"
            :placeholder="t('KANBAN.CUSTOM_FIELD_NAME_PLACEHOLDER')"
          />
          <label class="flex flex-col gap-1 text-sm font-medium text-slate-700 dark:text-slate-200">
            {{ t('KANBAN.CUSTOM_FIELD_TYPE') }}
            <select
              v-model="fieldForm.field_type"
              class="rounded-lg border border-slate-300 px-2 py-2 text-sm bg-white dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
            >
              <option
                v-for="option in fieldTypeOptions"
                :key="option.value"
                :value="option.value"
              >
                {{ option.label }}
              </option>
            </select>
          </label>
          <Input
            v-if="fieldForm.field_type === 'select'"
            v-model="fieldForm.optionsText"
            :label="t('KANBAN.CUSTOM_FIELD_OPTIONS')"
            :placeholder="t('KANBAN.CUSTOM_FIELD_OPTIONS_PLACEHOLDER')"
            :message="t('KANBAN.CUSTOM_FIELD_OPTIONS_HELP')"
          />
          <div class="flex gap-2">
            <button
              type="button"
              :disabled="isSavingField"
              class="rounded-lg bg-woot-500 px-3 py-2 text-sm font-medium text-white hover:bg-woot-600 disabled:opacity-50"
              @click="saveField"
            >
              {{ fieldForm.id ? t('KANBAN.SAVE') : t('KANBAN.CREATE') }}
            </button>
            <button
              v-if="fieldForm.id"
              type="button"
              class="rounded-lg border border-slate-300 px-3 py-2 text-sm font-medium text-slate-700 hover:bg-slate-50 dark:border-slate-600 dark:text-slate-200 dark:hover:bg-slate-700"
              @click="resetFieldForm"
            >
              {{ t('KANBAN.CANCEL') }}
            </button>
          </div>
        </div>
      </section>

      <section class="flex flex-col gap-3 border-t border-slate-200 pt-4 dark:border-slate-700">
        <h3 class="text-sm font-semibold text-slate-800 dark:text-slate-100">
          {{ t('KANBAN.CARD_DISPLAY') }}
        </h3>
        <div class="flex flex-col gap-2">
          <label
            v-for="option in displayOptions"
            :key="option.key"
            class="flex cursor-pointer items-center gap-2 text-sm text-slate-700 dark:text-slate-200"
          >
            <input
              v-model="cardDisplay[option.key]"
              type="checkbox"
              class="size-4 accent-woot-500"
            />
            {{ option.label }}
          </label>
        </div>
        <div>
          <button
            type="button"
            :disabled="isSavingDisplay"
            class="rounded-lg bg-woot-500 px-3 py-2 text-sm font-medium text-white hover:bg-woot-600 disabled:opacity-50"
            @click="saveCardDisplay"
          >
            {{ t('KANBAN.SAVE') }}
          </button>
        </div>
      </section>
    </div>
    <Dialog
      ref="confirmDialogRef"
      type="alert"
      :title="confirmTitle"
      :description="confirmDescription"
      :confirm-button-label="t('KANBAN.DELETE')"
      @confirm="onConfirmDialog"
    />
  </Dialog>
</template>
