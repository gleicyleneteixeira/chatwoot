<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';

const props = defineProps({
  deal: {
    type: Object,
    required: true,
  },
});

const { t } = useI18n();

const statusBadgeClass = computed(() => {
  if (props.deal.status === 'won') return 'bg-green-100 text-green-800';
  if (props.deal.status === 'lost') return 'bg-red-100 text-red-800';
  return 'bg-slate-100 text-slate-700';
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

const nextTaskClass = computed(() => {
  const nextEvent = props.deal.next_event;
  if (!nextEvent) return '';
  if (nextEvent.done) return 'bg-green-100 text-green-800';
  if (nextEvent.overdue) return 'bg-red-100 text-red-800';
  if (nextEvent.due_today) return 'bg-amber-100 text-amber-800';
  return 'bg-blue-100 text-blue-800';
});

const nextTaskLabel = computed(() => {
  const nextEvent = props.deal.next_event;
  if (!nextEvent) return t('KANBAN.NO_TASK');
  if (nextEvent.overdue) return t('KANBAN.OVERDUE');
  if (nextEvent.due_today) return t('KANBAN.DUE_TODAY');
  return nextEvent.title;
});
</script>

<template>
  <div
    class="cursor-pointer rounded-lg border border-slate-200 bg-white p-3 shadow-sm hover:border-woot-500"
  >
    <div class="flex items-start justify-between gap-2">
      <span class="text-sm font-medium text-slate-900">{{ deal.name }}</span>
      <span
        v-if="deal.status !== 'open'"
        class="shrink-0 rounded-full px-2 py-0.5 text-xs font-medium"
        :class="statusBadgeClass"
      >
        {{ statusLabel }}
      </span>
    </div>
    <div class="mt-2 flex items-center justify-between gap-2">
      <span class="flex items-center gap-1 text-xs text-slate-500">
        <span class="i-lucide-flag" :class="priorityClass" />
        {{ priorityLabel }}
      </span>
      <span
        v-if="deal.amount_in_cents > 0"
        class="rounded-full bg-green-100 px-2 py-0.5 text-xs font-medium text-green-800"
      >
        {{ formattedAmount }}
      </span>
    </div>
    <div class="mt-2">
      <span
        class="inline-block rounded-full px-2 py-0.5 text-xs"
        :class="nextTaskClass || 'bg-slate-100 text-slate-500'"
      >
        {{ nextTaskLabel }}
      </span>
    </div>
    <div class="mt-3 flex items-center justify-between gap-2 border-t border-slate-100 pt-2">
      <span class="truncate text-xs font-medium text-slate-700">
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
      <span v-if="deal.assignee" class="shrink-0 text-xs text-slate-500">
        {{ deal.assignee.name }}
      </span>
      <span v-else-if="deal.creator" class="shrink-0 text-xs text-slate-500">
        {{ deal.creator.name }}
      </span>
    </div>
  </div>
</template>
