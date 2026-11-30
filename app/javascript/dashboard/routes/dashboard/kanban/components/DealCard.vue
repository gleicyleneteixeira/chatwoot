<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';

const props = defineProps({
  deal: {
    type: Object,
    required: true,
  },
  cardDisplay: {
    type: Object,
    default: () => ({}),
  },
  customFieldDefinitions: {
    type: Array,
    default: () => [],
  },
});

const emit = defineEmits(['open-tasks']);

const { t } = useI18n();

// Tudo é visível por padrão; a configuração do funil só desliga o que o
// usuário desmarcou (a chave ausente ou true mostra, false esconde).
const isVisible = key => props.cardDisplay[key] !== false;

const formatCustomFieldValue = definition => {
  const value = props.deal.custom_attributes?.[String(definition.id)];
  if (value === '' || value === null || value === undefined) return null;
  if (definition.field_type === 'currency') {
    return new Intl.NumberFormat('pt-BR', {
      style: 'currency',
      currency: 'BRL',
    }).format(Number(value) || 0);
  }
  if (definition.field_type === 'date') {
    return new Date(`${value}T00:00:00`).toLocaleDateString('pt-BR');
  }
  return String(value);
};

const visibleCustomFields = computed(() =>
  props.customFieldDefinitions
    .map(definition => ({
      id: definition.id,
      label: definition.name,
      value: formatCustomFieldValue(definition),
    }))
    .filter(
      field =>
        field.value !== null &&
        isVisible(`custom_field_${field.id}`)
    )
);

const statusBadgeClass = computed(() => {
  if (props.deal.status === 'won') return 'bg-green-100 text-green-800 dark:bg-green-900/60 dark:text-green-200';
  if (props.deal.status === 'lost') return 'bg-red-100 text-red-800 dark:bg-red-900/60 dark:text-red-200';
  return 'bg-slate-100 text-slate-700 dark:bg-slate-700 dark:text-slate-200';
});

const statusLabel = computed(() => {
  if (props.deal.status === 'won') return t('KANBAN.STATUS_WON');
  if (props.deal.status === 'lost') return t('KANBAN.STATUS_LOST');
  return t('KANBAN.STATUS_OPEN');
});

const priorityClass = computed(() => {
  if (props.deal.priority_level === 'high') return 'text-red-500';
  if (props.deal.priority_level === 'medium') return 'text-amber-500';
  if (props.deal.priority_level === 'low') return 'text-green-500';
  return 'text-slate-400';
});

const priorityLabel = computed(() => {
  if (props.deal.priority_level === 'high') return t('KANBAN.PRIORITY_HIGH');
  if (props.deal.priority_level === 'medium')
    return t('KANBAN.PRIORITY_MEDIUM');
  if (props.deal.priority_level === 'low') return t('KANBAN.PRIORITY_LOW');
  return t('KANBAN.PRIORITY_NONE');
});

const formattedAmount = computed(() => {
  const amount = (props.deal.amount_in_cents || 0) / 100;
  return new Intl.NumberFormat('pt-BR', {
    style: 'currency',
    currency: 'BRL',
  }).format(amount);
});

// O estado do prazo é calculado aqui, no horário local do navegador, a
// partir de scheduled_at: os flags overdue/due_today que vêm do backend
// são calculados no fuso do servidor (UTC), e a "hoje" da usuária
// (America/Sao_Paulo) diverge dele por algumas horas todo dia. O
// vencimento é por data e hora, não só por dia:
// - verde: dia futuro; amarelo: vence hoje e ainda não passou da hora;
// - vermelho: data e hora já passaram.
const taskDueState = computed(() => {
  const nextEvent = props.deal.next_event;
  if (!nextEvent?.scheduled_at || nextEvent.done) return 'none';
  const due = new Date(nextEvent.scheduled_at);
  const now = new Date();
  if (now > due) return 'overdue';
  const sameDay =
    due.getFullYear() === now.getFullYear() &&
    due.getMonth() === now.getMonth() &&
    due.getDate() === now.getDate();
  return sameDay ? 'due_today' : 'future';
});

const taskDueClass = computed(() => {
  if (taskDueState.value === 'overdue') return 'bg-red-100 text-red-800 dark:bg-red-900/60 dark:text-red-200';
  if (taskDueState.value === 'due_today')
    return 'bg-amber-100 text-amber-800 dark:bg-amber-900/60 dark:text-amber-200';
  if (taskDueState.value === 'future') return 'bg-green-100 text-green-800 dark:bg-green-900/60 dark:text-green-200';
  return 'bg-slate-100 text-slate-500 dark:bg-slate-700 dark:text-slate-400';
});

const dueDateTime = computed(() => {
  const due = new Date(props.deal.next_event.scheduled_at);
  return due.toLocaleString('pt-BR', {
    day: '2-digit',
    month: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
  });
});

const dueTime = computed(() => {
  const due = new Date(props.deal.next_event.scheduled_at);
  return due.toLocaleTimeString('pt-BR', {
    hour: '2-digit',
    minute: '2-digit',
  });
});

const taskDueText = computed(() => {
  if (taskDueState.value === 'none') return t('KANBAN.NO_TASK');
  if (taskDueState.value === 'overdue')
    return `${t('KANBAN.OVERDUE')} · ${dueDateTime.value}`;
  if (taskDueState.value === 'due_today')
    return `${t('KANBAN.DUE_TODAY')} · ${dueTime.value}`;
  return dueDateTime.value;
});
</script>

<template>
  <div
    class="cursor-pointer rounded-lg border border-slate-200 bg-white p-3 shadow-sm hover:border-woot-500 dark:border-slate-700 dark:bg-slate-800"
  >
    <div class="flex items-start justify-between gap-2">
      <span class="text-sm font-medium text-slate-900 dark:text-slate-100">{{ deal.name }}</span>
      <span
        v-if="deal.status !== 'open'"
        class="shrink-0 rounded-full px-2 py-0.5 text-xs font-medium"
        :class="statusBadgeClass"
      >
        {{ statusLabel }}
      </span>
    </div>
    <div
      v-if="(isVisible('priority') && deal.priority_level && deal.priority_level !== 'none') || (isVisible('amount') && deal.amount_in_cents > 0)"
      class="mt-2 flex items-center justify-between gap-2"
    >
      <span
        v-if="isVisible('priority') && deal.priority_level && deal.priority_level !== 'none'"
        class="flex items-center gap-1 text-xs text-slate-500 dark:text-slate-400"
      >
        <span class="i-lucide-flag" :class="priorityClass" />
        {{ priorityLabel }}
      </span>
      <span
        v-if="isVisible('amount') && deal.amount_in_cents > 0"
        class="rounded-full bg-green-100 px-2 py-0.5 text-xs font-medium text-green-800 dark:bg-green-900/60 dark:text-green-200"
      >
        {{ formattedAmount }}
      </span>
    </div>
    <div v-if="isVisible('next_task') && taskDueState !== 'none'" class="mt-2">
      <button
        type="button"
        class="flex max-w-full items-center gap-1 rounded-full px-2 py-0.5 text-xs hover:opacity-80"
        :class="taskDueClass"
        :title="
          deal.next_event?.title || t('KANBAN.TASKS')
        "
        @click.stop="emit('open-tasks', deal)"
      >
        <span class="i-lucide-clock shrink-0" />
        <span class="shrink-0">{{ taskDueText }}</span>
        <span v-if="deal.next_event?.title" class="min-w-0 truncate">
          · {{ deal.next_event.title }}
        </span>
      </button>
    </div>
    <div
      v-if="visibleCustomFields.length > 0"
      class="mt-2 flex flex-col items-start gap-1"
    >
      <span
        v-for="field in visibleCustomFields"
        :key="field.id"
        class="max-w-full truncate rounded-full bg-slate-100 px-2 py-0.5 text-xs font-medium text-slate-700 dark:bg-slate-700 dark:text-slate-200"
      >
        {{ field.label }}: {{ field.value }}
      </span>
    </div>
    <div class="mt-3 flex items-center justify-between gap-2 border-t border-slate-100 pt-2 dark:border-slate-700">
      <span
        v-if="isVisible('contact')"
        class="truncate text-xs font-medium text-slate-700 dark:text-slate-200"
      >
        {{ deal.contact?.name || '' }}
      </span>
      <router-link
        v-if="deal.conversation?.display_id"
        :to="{
          name: 'inbox_conversation',
          params: { conversation_id: deal.conversation.display_id },
        }"
        class="shrink-0 text-woot-500 hover:underline"
        :title="t('KANBAN.CONVERSATION')"
        @click.stop
      >
        <span class="i-lucide-message-circle text-base" />
      </router-link>
      <span
        v-if="isVisible('assignee') && deal.assignee"
        class="shrink-0 text-xs text-slate-500 dark:text-slate-400"
      >
        {{ deal.assignee.name }}
      </span>
      <span
        v-else-if="isVisible('assignee') && deal.creator"
        class="shrink-0 text-xs text-slate-500 dark:text-slate-400"
      >
        {{ deal.creator.name }}
      </span>
    </div>
  </div>
</template>
