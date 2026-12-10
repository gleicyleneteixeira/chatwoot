<script setup>
import { ref, computed } from 'vue';
import { useI18n } from 'vue-i18n';
import ChannelIcon from 'dashboard/components-next/icon/ChannelIcon.vue';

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

// Clicar no selo do campo copia o valor (o que aparece no card) para a
// área de transferência; o ícone vira um ✓ por 1,5s para confirmar.
const copiedFieldId = ref(null);

const copyFieldValue = async field => {
  if (!field.value || !navigator?.clipboard) return;
  try {
    await navigator.clipboard.writeText(field.value);
    copiedFieldId.value = field.id;
    setTimeout(() => {
      if (copiedFieldId.value === field.id) copiedFieldId.value = null;
    }, 1500);
  } catch {
    // Sem acesso à área de transferência; o valor continua visível no card.
  }
};

// O balão da conversa mostra o ícone do canal na cor da marca (WhatsApp
// verde, TikTok, etc.), igual à lista de conversas; sem canal, o balão
// genérico de antes. ChannelIcon lê channel_type/medium da conversa.
const channelInbox = computed(() => props.deal.conversation ?? null);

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

const priorityMarks = computed(() => {
  if (props.deal.priority_level === 'high') return '!!!';
  if (props.deal.priority_level === 'medium') return '!!';
  if (props.deal.priority_level === 'low') return '!';
  return '';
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

// Contador do atraso: menos de 1h em minutos, até 23h59 em horas,
// a partir de 1 dia em dias (1, 2, 3...).
const overdueText = computed(() => {
  const due = new Date(props.deal.next_event.scheduled_at);
  const diffMs = Date.now() - due.getTime();
  const diffMinutes = Math.floor(diffMs / 60_000);
  if (diffMinutes < 60) {
    return t('KANBAN.OVERDUE_MINUTES', { count: Math.max(diffMinutes, 1) });
  }
  const diffHours = Math.floor(diffMs / 3_600_000);
  if (diffHours < 24) {
    return t('KANBAN.OVERDUE_HOURS', { count: diffHours });
  }
  const diffDays = Math.floor(diffMs / 86_400_000);
  if (diffDays === 1) return t('KANBAN.OVERDUE_DAY');
  return t('KANBAN.OVERDUE_DAYS', { count: diffDays });
});

const taskDueText = computed(() => {
  if (taskDueState.value === 'none') return t('KANBAN.NO_TASK');
  if (taskDueState.value === 'overdue') return overdueText.value;
  if (taskDueState.value === 'due_today')
    return `${t('KANBAN.DUE_TODAY')} · ${dueTime.value}`;
  return dueDateTime.value;
});

// A borda do card acompanha a cor do prazo: verde em dia, amarelo vence
// hoje, vermelho vencido. Sem tarefa com data, a borda fica neutra.
const cardBorderClass = computed(() => {
  if (taskDueState.value === 'overdue')
    return 'border-2 border-red-500 dark:border-red-500';
  if (taskDueState.value === 'due_today')
    return 'border-2 border-amber-500 dark:border-amber-500';
  if (taskDueState.value === 'future')
    return 'border-2 border-green-500 dark:border-green-500';
  return 'border border-slate-200 dark:border-slate-700';
});

// Selo de negócio parado: dias desde a última troca de etapa (ou a
// criação, se nunca trocou); só para negócios abertos, a partir de 3 dias.
const stalledDays = computed(() => {
  if (props.deal.status !== 'open' || !props.deal.last_stage_change_at) return 0;
  const diffMs =
    Date.now() - new Date(props.deal.last_stage_change_at).getTime();
  return Math.floor(diffMs / 86_400_000);
});

const stalledClass = computed(() => {
  if (stalledDays.value >= 7)
    return 'bg-red-100 text-red-800 dark:bg-red-900/60 dark:text-red-200';
  return 'bg-amber-100 text-amber-800 dark:bg-amber-900/60 dark:text-amber-200';
});

// Data prevista de fechamento: a data vem do servidor como "AAAA-MM-DD";
// o "T00:00:00" faz o navegador ler como data local, não UTC.
const closeDate = computed(() => {
  if (!props.deal.expected_close_at) return null;
  return new Date(`${props.deal.expected_close_at}T00:00:00`);
});

const closeOverdue = computed(() => {
  if (props.deal.status !== 'open' || !closeDate.value) return false;
  const today = new Date();
  today.setHours(0, 0, 0, 0);
  return closeDate.value < today;
});

const closeDateText = computed(() => {
  if (!closeDate.value) return '';
  return closeDate.value.toLocaleDateString('pt-BR', {
    day: '2-digit',
    month: '2-digit',
  });
});

const closeDateFull = computed(() => {
  if (!closeDate.value) return '';
  return closeDate.value.toLocaleDateString('pt-BR');
});

// Pontuação do lead: só aparece quando o negócio tem pontos; a cor é a
// da categoria (quente/morno/frio) do funil.
const scoreCategory = computed(() => props.deal.score_category || 'cold');

const scoreBadgeClass = computed(() => {
  if (scoreCategory.value === 'hot')
    return 'bg-red-100 text-red-800 dark:bg-red-900/60 dark:text-red-200';
  if (scoreCategory.value === 'warm')
    return 'bg-amber-100 text-amber-800 dark:bg-amber-900/60 dark:text-amber-200';
  return 'bg-sky-100 text-sky-800 dark:bg-sky-900/60 dark:text-sky-200';
});

const scoreLabel = computed(() => {
  if (scoreCategory.value === 'hot') return t('KANBAN.LEAD_SCORING_CATEGORY_HOT');
  if (scoreCategory.value === 'warm') return t('KANBAN.LEAD_SCORING_CATEGORY_WARM');
  return t('KANBAN.LEAD_SCORING_CATEGORY_COLD');
});

// Avatar de iniciais, estilo Krayin: sem foto do contato (decisão da
// usuária, para não sobrecarregar o servidor), só as iniciais do nome.
// A cor é sorteada da lista de tons suaves pelo nome, sempre a mesma
// para o mesmo contato.
const avatarInitials = computed(() => {
  const name = (props.deal.contact?.name || props.deal.name || '?').trim();
  const parts = name.split(/\s+/).filter(Boolean);
  const first = parts[0]?.[0] || '?';
  const second = parts.length > 1 ? parts[parts.length - 1][0] : '';
  return (first + second).toUpperCase();
});

const avatarColorClass = computed(() => {
  const palette = [
    'bg-amber-100 text-amber-800 dark:bg-amber-900/60 dark:text-amber-200',
    'bg-sky-100 text-sky-800 dark:bg-sky-900/60 dark:text-sky-200',
    'bg-emerald-100 text-emerald-800 dark:bg-emerald-900/60 dark:text-emerald-200',
    'bg-violet-100 text-violet-800 dark:bg-violet-900/60 dark:text-violet-200',
    'bg-rose-100 text-rose-800 dark:bg-rose-900/60 dark:text-rose-200',
    'bg-teal-100 text-teal-800 dark:bg-teal-900/60 dark:text-teal-200',
  ];
  const name = props.deal.contact?.name || props.deal.name || '';
  let hash = 0;
  for (let i = 0; i < name.length; i += 1) hash += name.charCodeAt(i);
  return palette[hash % palette.length];
});

// Segunda linha do card: empresa (PJ) ou nome do contato.
const secondLine = computed(
  () => props.deal.company_name || props.deal.contact?.name || ''
);
</script>

<template>
  <div
    class="cursor-pointer rounded-lg bg-white p-3 shadow-sm hover:border-woot-500 dark:bg-slate-800"
    :class="cardBorderClass"
  >
    <div class="flex items-start gap-2.5">
      <span
        class="flex h-10 w-10 shrink-0 items-center justify-center rounded-full text-sm font-semibold"
        :class="avatarColorClass"
      >
        {{ avatarInitials }}
      </span>
      <div class="min-w-0 flex-1">
        <div class="flex items-start justify-between gap-2">
          <span class="truncate text-sm font-semibold text-slate-900 dark:text-slate-100">
            {{ deal.name }}
          </span>
          <span
            v-if="stalledDays >= 3"
            class="i-lucide-triangle-alert shrink-0 text-base text-red-500"
            :title="t('KANBAN.STALLED_DAYS', { count: stalledDays })"
          />
        </div>
        <p
          v-if="secondLine"
          class="truncate text-xs text-slate-500 dark:text-slate-400"
        >
          {{ secondLine }}
        </p>
      </div>
      <span
        v-if="deal.status !== 'open'"
        class="shrink-0 rounded-full px-2 py-0.5 text-xs font-medium"
        :class="statusBadgeClass"
      >
        {{ statusLabel }}
      </span>
    </div>
    <div class="mt-2.5 flex flex-wrap gap-1">
      <span
        v-if="isVisible('amount') && deal.amount_in_cents > 0"
        class="rounded-full bg-green-100 px-2 py-0.5 text-xs font-medium text-green-800 dark:bg-green-900/60 dark:text-green-200"
      >
        {{ formattedAmount }}
      </span>
      <span
        v-if="isVisible('priority') && deal.priority_level && deal.priority_level !== 'none'"
        class="flex items-center gap-1 rounded-full bg-slate-100 px-2 py-0.5 text-xs font-medium text-slate-700 dark:bg-slate-700 dark:text-slate-200"
      >
        <span class="font-bold" :class="priorityClass">{{ priorityMarks }}</span>
        {{ priorityLabel }}
      </span>
      <span
        v-if="(deal.score || 0) > 0"
        class="rounded-full px-2 py-0.5 text-xs font-medium"
        :class="scoreBadgeClass"
      >
        {{ scoreLabel }} · {{ deal.score }}
      </span>
      <span
        v-if="deal.contact_type === 'company'"
        class="rounded-full bg-slate-100 px-2 py-0.5 text-xs font-medium text-slate-700 dark:bg-slate-700 dark:text-slate-200"
        :title="deal.company_name || t('KANBAN.CONTACT_TYPE_COMPANY')"
      >
        PJ
      </span>
      <span
        v-if="deal.products && deal.products.length > 0"
        class="rounded-full bg-slate-100 px-2 py-0.5 text-xs font-medium text-slate-700 dark:bg-slate-700 dark:text-slate-200"
        :title="deal.products.map(item => item.product_name).join(', ')"
      >
        {{ t('KANBAN.PRODUCT_COUNT', { COUNT: deal.products.length }) }}
      </span>
      <span
        v-if="stalledDays >= 3"
        class="rounded-full px-2 py-0.5 text-xs font-medium"
        :class="stalledClass"
      >
        {{ t('KANBAN.STALLED_DAYS', { count: stalledDays }) }}
      </span>
    </div>
    <div v-if="deal.expected_close_at && deal.status === 'open'" class="mt-2">
      <span
        v-if="closeOverdue"
        class="rounded-full bg-red-100 px-2 py-0.5 text-xs font-medium text-red-800 dark:bg-red-900/60 dark:text-red-200"
      >
        {{ t('KANBAN.CLOSE_OVERDUE', { date: closeDateText }) }}
      </span>
      <span
        v-else
        class="rounded-full bg-slate-100 px-2 py-0.5 text-xs font-medium text-slate-700 dark:bg-slate-700 dark:text-slate-200"
      >
        {{ t('KANBAN.CLOSE_DATE', { date: closeDateFull }) }}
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
      <button
        v-for="field in visibleCustomFields"
        :key="field.id"
        type="button"
        class="flex max-w-full items-center gap-1 truncate rounded-full bg-slate-100 px-2 py-0.5 text-xs font-medium text-slate-700 hover:bg-slate-200 dark:bg-slate-700 dark:text-slate-200 dark:hover:bg-slate-600"
        :title="
          copiedFieldId === field.id
            ? t('KANBAN.COPIED')
            : t('KANBAN.COPY_VALUE')
        "
        @click.stop="copyFieldValue(field)"
      >
        <span class="truncate">{{ field.label }}: {{ field.value }}</span>
        <span
          class="shrink-0"
          :class="
            copiedFieldId === field.id ? 'i-lucide-check' : 'i-lucide-copy'
          "
        />
      </button>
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
        <ChannelIcon
          v-if="channelInbox?.channel_type"
          :inbox="channelInbox"
          use-brand-icon
          class="size-4 shrink-0"
        />
        <span v-else class="i-lucide-message-circle text-base" />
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
