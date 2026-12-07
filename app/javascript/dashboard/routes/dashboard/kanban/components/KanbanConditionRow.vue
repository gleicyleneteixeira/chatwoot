<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';

// Uma condição: campo + operador + valor. Usada pelas regras de automação
// e pelas regras de pontuação (mesmo formato nos dois lugares).
const props = defineProps({
  condition: {
    type: Object,
    required: true,
  },
  stages: {
    type: Array,
    default: () => [],
  },
  agents: {
    type: Array,
    default: () => [],
  },
});

const emit = defineEmits(['update', 'remove']);

const { t } = useI18n();

const fieldOptions = [
  { value: 'stage_id', label: 'AUTOMATION_RULE_CONDITION_FIELD_STAGE' },
  { value: 'status', label: 'AUTOMATION_RULE_CONDITION_FIELD_STATUS' },
  {
    value: 'priority_level',
    label: 'AUTOMATION_RULE_CONDITION_FIELD_PRIORITY',
  },
  { value: 'amount', label: 'AUTOMATION_RULE_CONDITION_FIELD_AMOUNT' },
  { value: 'assignee_id', label: 'AUTOMATION_RULE_CONDITION_FIELD_ASSIGNEE' },
  { value: 'age_days', label: 'AUTOMATION_RULE_CONDITION_FIELD_AGE_DAYS' },
  {
    value: 'stalled_days',
    label: 'AUTOMATION_RULE_CONDITION_FIELD_STALLED_DAYS',
  },
  { value: 'has_reply', label: 'AUTOMATION_RULE_CONDITION_FIELD_HAS_REPLY' },
  {
    value: 'tasks_done_count',
    label: 'AUTOMATION_RULE_CONDITION_FIELD_TASKS_DONE_COUNT',
  },
];

const numericFields = ['amount', 'age_days', 'stalled_days', 'tasks_done_count'];

const operatorOptions = computed(() => {
  if (numericFields.includes(props.condition.field)) {
    return ['eq', 'gt', 'gte', 'lt', 'lte'];
  }
  return ['eq'];
});

const statusOptions = [
  { value: 'open', label: 'KANBAN.STATUS_OPEN' },
  { value: 'won', label: 'KANBAN.STATUS_WON' },
  { value: 'lost', label: 'KANBAN.STATUS_LOST' },
];

const priorityOptions = [
  { value: 'none', label: 'KANBAN.PRIORITY_NONE' },
  { value: 'low', label: 'KANBAN.PRIORITY_LOW' },
  { value: 'medium', label: 'KANBAN.PRIORITY_MEDIUM' },
  { value: 'high', label: 'KANBAN.PRIORITY_HIGH' },
];

const field = computed({
  get: () => props.condition.field || 'stage_id',
  set: value =>
    emit('update', { ...props.condition, field: value, operator: 'eq', value: '' }),
});

const operator = computed({
  get: () => props.condition.operator || 'eq',
  set: value => emit('update', { ...props.condition, operator: value }),
});

const value = computed({
  get: () => props.condition.value ?? '',
  set: newValue => emit('update', { ...props.condition, value: newValue }),
});

const isNumericField = computed(() =>
  numericFields.includes(props.condition.field)
);
</script>

<template>
  <div class="flex flex-wrap items-center gap-2 rounded-lg border border-slate-200 p-2 dark:border-slate-700">
    <select
      v-model="field"
      class="min-w-0 flex-1 rounded-lg border border-slate-300 px-2 py-1.5 text-sm bg-white dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
      :aria-label="t('KANBAN.AUTOMATION_RULE_CONDITION_FIELD')"
    >
      <option
        v-for="option in fieldOptions"
        :key="option.value"
        :value="option.value"
      >
        {{ t(`KANBAN.${option.label}`) }}
      </option>
    </select>
    <select
      v-model="operator"
      class="rounded-lg border border-slate-300 px-2 py-1.5 text-sm bg-white dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
      :aria-label="t('KANBAN.AUTOMATION_RULE_CONDITION_OPERATOR')"
    >
      <option
        v-for="option in operatorOptions"
        :key="option"
        :value="option"
      >
        {{ t(`KANBAN.AUTOMATION_RULE_CONDITION_OPERATOR_${option.toUpperCase()}`) }}
      </option>
    </select>
    <select
      v-if="field === 'stage_id'"
      v-model="value"
      class="min-w-0 flex-1 rounded-lg border border-slate-300 px-2 py-1.5 text-sm bg-white dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
      :aria-label="t('KANBAN.AUTOMATION_RULE_CONDITION_VALUE')"
    >
      <option
        v-for="stage in stages"
        :key="stage.id"
        :value="stage.id"
      >
        {{ stage.name }}
      </option>
    </select>
    <select
      v-else-if="field === 'status'"
      v-model="value"
      class="min-w-0 flex-1 rounded-lg border border-slate-300 px-2 py-1.5 text-sm bg-white dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
      :aria-label="t('KANBAN.AUTOMATION_RULE_CONDITION_VALUE')"
    >
      <option
        v-for="option in statusOptions"
        :key="option.value"
        :value="option.value"
      >
        {{ t(option.label) }}
      </option>
    </select>
    <select
      v-else-if="field === 'priority_level'"
      v-model="value"
      class="min-w-0 flex-1 rounded-lg border border-slate-300 px-2 py-1.5 text-sm bg-white dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
      :aria-label="t('KANBAN.AUTOMATION_RULE_CONDITION_VALUE')"
    >
      <option
        v-for="option in priorityOptions"
        :key="option.value"
        :value="option.value"
      >
        {{ t(option.label) }}
      </option>
    </select>
    <select
      v-else-if="field === 'assignee_id'"
      v-model="value"
      class="min-w-0 flex-1 rounded-lg border border-slate-300 px-2 py-1.5 text-sm bg-white dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
      :aria-label="t('KANBAN.AUTOMATION_RULE_CONDITION_VALUE')"
    >
      <option value="none">
        {{ t('KANBAN.AUTOMATION_RULE_CONDITION_VALUE_NONE') }}
      </option>
      <option
        v-for="agent in agents"
        :key="agent.id"
        :value="agent.id"
      >
        {{ agent.name }}
      </option>
    </select>
    <select
      v-else-if="field === 'has_reply'"
      v-model="value"
      class="min-w-0 flex-1 rounded-lg border border-slate-300 px-2 py-1.5 text-sm bg-white dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
      :aria-label="t('KANBAN.AUTOMATION_RULE_CONDITION_VALUE')"
    >
      <option :value="true">
        {{ t('KANBAN.AUTOMATION_RULE_CONDITION_VALUE_YES') }}
      </option>
      <option :value="false">
        {{ t('KANBAN.AUTOMATION_RULE_CONDITION_VALUE_NO') }}
      </option>
    </select>
    <input
      v-else-if="isNumericField"
      v-model="value"
      type="number"
      min="0"
      class="min-w-0 flex-1 rounded-lg border border-slate-300 px-2 py-1.5 text-sm bg-white dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
      :aria-label="t('KANBAN.AUTOMATION_RULE_CONDITION_VALUE')"
    />
    <button
      type="button"
      class="shrink-0 rounded px-2 py-1 text-xs font-medium text-red-600 hover:bg-red-50 dark:text-red-400 dark:hover:bg-red-900/30"
      @click="$emit('remove')"
    >
      {{ t('KANBAN.DELETE') }}
    </button>
  </div>
</template>
