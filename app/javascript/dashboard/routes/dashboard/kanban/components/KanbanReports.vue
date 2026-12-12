<script setup>
import { computed, onMounted } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore } from 'vuex';

const props = defineProps({
  deals: {
    type: Array,
    default: () => [],
  },
  stages: {
    type: Array,
    default: () => [],
  },
});

const { t } = useI18n();
const store = useStore();

// LTV: soma dos negócios ganhos por contato, em toda a conta (não só
// neste funil). Carrega uma vez ao abrir os relatórios.
const customerLtv = computed(() => store.getters['kanban/getCustomerLtv']);

onMounted(() => {
  if (!customerLtv.value?.length) {
    store.dispatch('kanban/getCustomerLtv');
  }
});

const formatBRL = value =>
  new Intl.NumberFormat('pt-BR', {
    style: 'currency',
    currency: 'BRL',
  }).format(value || 0);

const openDeals = computed(() =>
  props.deals.filter(deal => deal.status === 'open')
);
const wonDeals = computed(() =>
  props.deals.filter(deal => deal.status === 'won')
);
const lostDeals = computed(() =>
  props.deals.filter(deal => deal.status === 'lost')
);

const sumValue = deals =>
  deals.reduce((total, deal) => total + (deal.amount_in_cents || 0), 0) / 100;

const conversionRate = computed(() => {
  const decided = wonDeals.value.length + lostDeals.value.length;
  if (!decided) return 0;
  return Math.round((wonDeals.value.length / decided) * 100);
});

// Altura da coluna em % do maior valor; mínimo de 3% para o valor aparecer.
const barHeight = (value, max) => {
  if (!value || !max) return 0;
  return Math.max(3, (value / max) * 100);
};

const valueByStage = computed(() => {
  const rows = props.stages.map(stage => {
    const stageDeals = openDeals.value.filter(
      deal => deal.stage_id === stage.id
    );
    return {
      id: stage.id,
      name: stage.name,
      count: stageDeals.length,
      value: sumValue(stageDeals),
    };
  });
  const max = Math.max(0, ...rows.map(row => row.value));
  return rows.map(row => ({ ...row, height: barHeight(row.value, max) }));
});

const wonLost = computed(() => {
  const wonValue = sumValue(wonDeals.value);
  const lostValue = sumValue(lostDeals.value);
  const max = Math.max(wonValue, lostValue);
  return [
    {
      key: 'won',
      label: t('KANBAN.REPORTS_WON'),
      count: wonDeals.value.length,
      value: wonValue,
      height: barHeight(wonValue, max),
      barClass: 'bg-green-500',
    },
    {
      key: 'lost',
      label: t('KANBAN.REPORTS_LOST'),
      count: lostDeals.value.length,
      value: lostValue,
      height: barHeight(lostValue, max),
      barClass: 'bg-rose-500',
    },
  ];
});

const monthKey = value => {
  if (!value) return '';
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return '';
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}`;
};

const lastSixMonths = computed(() => {
  const keys = [];
  const now = new Date();
  for (let i = 5; i >= 0; i -= 1) {
    const date = new Date(now.getFullYear(), now.getMonth() - i, 1);
    keys.push(
      `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}`
    );
  }
  return keys;
});

const monthly = computed(() => {
  const rows = lastSixMonths.value.map(key => {
    const won = wonDeals.value.filter(deal => monthKey(deal.won_at) === key);
    const lost = lostDeals.value.filter(
      deal => monthKey(deal.lost_at) === key
    );
    return {
      key,
      label: new Date(`${key}-01T00:00:00`).toLocaleDateString('pt-BR', {
        month: 'short',
        year: '2-digit',
      }),
      wonValue: sumValue(won),
      lostValue: sumValue(lost),
      wonCount: won.length,
      lostCount: lost.length,
    };
  });
  const max = Math.max(
    0,
    ...rows.flatMap(row => [row.wonValue, row.lostValue])
  );
  return rows.map(row => ({
    ...row,
    wonHeight: barHeight(row.wonValue, max),
    lostHeight: barHeight(row.lostValue, max),
  }));
});

const lossReasons = computed(() => {
  const counts = {};
  lostDeals.value.forEach(deal => {
    const reason =
      (deal.lost_reason || '').trim() || t('KANBAN.REPORTS_NO_REASON');
    counts[reason] = (counts[reason] || 0) + 1;
  });
  const rows = Object.entries(counts).map(([label, count]) => ({
    label,
    count,
  }));
  rows.sort((a, b) => b.count - a.count);
  const max = Math.max(0, ...rows.map(row => row.count));
  return rows.map(row => ({ ...row, width: barHeight(row.count, max) }));
});
</script>

<template>
  <div class="flex min-h-0 flex-1 flex-col gap-6 overflow-y-auto pb-4">
    <div class="grid grid-cols-2 gap-3 lg:grid-cols-4">
      <div
        class="rounded-lg border border-slate-200 bg-white p-4 dark:border-slate-700 dark:bg-slate-800"
      >
        <p class="text-sm text-slate-500 dark:text-slate-400">
          {{ t('KANBAN.REPORTS_OPEN') }}
        </p>
        <p
          class="mt-1 text-xl font-semibold text-slate-900 dark:text-white"
        >
          {{ openDeals.length }} {{ t('KANBAN.DEALS') }}
        </p>
        <p class="text-sm text-slate-500 dark:text-slate-400">
          {{ formatBRL(sumValue(openDeals)) }}
        </p>
      </div>
      <div
        class="rounded-lg border border-slate-200 bg-white p-4 dark:border-slate-700 dark:bg-slate-800"
      >
        <p class="text-sm text-green-700 dark:text-green-300">
          {{ t('KANBAN.REPORTS_WON') }}
        </p>
        <p
          class="mt-1 text-xl font-semibold text-slate-900 dark:text-white"
        >
          {{ wonDeals.length }} {{ t('KANBAN.DEALS') }}
        </p>
        <p class="text-sm text-slate-500 dark:text-slate-400">
          {{ formatBRL(sumValue(wonDeals)) }}
        </p>
      </div>
      <div
        class="rounded-lg border border-slate-200 bg-white p-4 dark:border-slate-700 dark:bg-slate-800"
      >
        <p class="text-sm text-rose-700 dark:text-rose-300">
          {{ t('KANBAN.REPORTS_LOST') }}
        </p>
        <p
          class="mt-1 text-xl font-semibold text-slate-900 dark:text-white"
        >
          {{ lostDeals.length }} {{ t('KANBAN.DEALS') }}
        </p>
        <p class="text-sm text-slate-500 dark:text-slate-400">
          {{ formatBRL(sumValue(lostDeals)) }}
        </p>
      </div>
      <div
        class="rounded-lg border border-slate-200 bg-white p-4 dark:border-slate-700 dark:bg-slate-800"
      >
        <p class="text-sm text-slate-500 dark:text-slate-400">
          {{ t('KANBAN.REPORTS_CONVERSION') }}
        </p>
        <p
          class="mt-1 text-xl font-semibold text-slate-900 dark:text-white"
        >
          {{ conversionRate }}%
        </p>
        <p class="text-sm text-slate-500 dark:text-slate-400">
          {{ wonDeals.length }} {{ t('KANBAN.REPORTS_WON') }} ·
          {{ lostDeals.length }} {{ t('KANBAN.REPORTS_LOST') }}
        </p>
      </div>
    </div>
    <p
      v-if="deals.length === 0"
      class="text-sm text-slate-500 dark:text-slate-400"
    >
      {{ t('KANBAN.REPORTS_NO_DATA') }}
    </p>
    <template v-else>
      <section
        class="rounded-lg border border-slate-200 bg-white p-4 dark:border-slate-700 dark:bg-slate-800"
      >
        <h3 class="text-sm font-semibold text-slate-800 dark:text-slate-100">
          {{ t('KANBAN.REPORTS_VALUE_BY_STAGE') }}
        </h3>
        <div class="mt-4 flex h-48 items-end gap-3">
          <div
            v-for="stage in valueByStage"
            :key="stage.id"
            class="flex h-full min-w-0 flex-1 flex-col items-center justify-end gap-1"
          >
            <span
              class="text-xs font-medium text-slate-700 dark:text-slate-200"
            >
              {{ formatBRL(stage.value) }}
            </span>
            <div class="flex w-full flex-1 items-end justify-center">
              <div
                class="w-full max-w-16 rounded-t bg-woot-500"
                :style="{ height: `${stage.height}%` }"
              />
            </div>
            <span
              class="w-full truncate text-center text-xs text-slate-500 dark:text-slate-400"
            >
              {{ stage.name }} · {{ stage.count }}
            </span>
          </div>
        </div>
      </section>
      <section
        class="rounded-lg border border-slate-200 bg-white p-4 dark:border-slate-700 dark:bg-slate-800"
      >
        <h3 class="text-sm font-semibold text-slate-800 dark:text-slate-100">
          {{ t('KANBAN.REPORTS_WON_VS_LOST') }}
        </h3>
        <div class="mt-4 flex h-48 items-end justify-center gap-10">
          <div
            v-for="item in wonLost"
            :key="item.key"
            class="flex h-full flex-col items-center justify-end gap-1"
          >
            <span
              class="text-xs font-medium text-slate-700 dark:text-slate-200"
            >
              {{ formatBRL(item.value) }}
            </span>
            <div class="flex w-16 flex-1 items-end justify-center">
              <div
                class="w-full rounded-t"
                :class="item.barClass"
                :style="{ height: `${item.height}%` }"
              />
            </div>
            <span class="text-xs text-slate-500 dark:text-slate-400">
              {{ item.label }} · {{ item.count }}
            </span>
          </div>
        </div>
      </section>
      <section
        class="rounded-lg border border-slate-200 bg-white p-4 dark:border-slate-700 dark:bg-slate-800"
      >
        <h3 class="text-sm font-semibold text-slate-800 dark:text-slate-100">
          {{ t('KANBAN.REPORTS_WON_VS_LOST_BY_MONTH') }}
        </h3>
        <div class="mt-4 flex h-48 items-end gap-3">
          <div
            v-for="month in monthly"
            :key="month.key"
            class="flex h-full min-w-0 flex-1 flex-col items-center justify-end gap-1"
          >
            <div class="flex w-full flex-1 items-end justify-center gap-1">
              <div
                class="flex h-full w-6 flex-col justify-end"
                :title="`${t('KANBAN.REPORTS_WON')}: ${formatBRL(month.wonValue)} (${month.wonCount})`"
              >
                <div
                  class="w-full rounded-t bg-green-500"
                  :style="{ height: `${month.wonHeight}%` }"
                />
              </div>
              <div
                class="flex h-full w-6 flex-col justify-end"
                :title="`${t('KANBAN.REPORTS_LOST')}: ${formatBRL(month.lostValue)} (${month.lostCount})`"
              >
                <div
                  class="w-full rounded-t bg-rose-500"
                  :style="{ height: `${month.lostHeight}%` }"
                />
              </div>
            </div>
            <span class="text-xs text-slate-500 dark:text-slate-400">
              {{ month.label }}
            </span>
          </div>
        </div>
        <p class="mt-3 flex items-center gap-4 text-xs text-slate-500 dark:text-slate-400">
          <span class="flex items-center gap-1">
            <span class="inline-block h-3 w-3 rounded-sm bg-green-500" />
            {{ t('KANBAN.REPORTS_WON') }}
          </span>
          <span class="flex items-center gap-1">
            <span class="inline-block h-3 w-3 rounded-sm bg-rose-500" />
            {{ t('KANBAN.REPORTS_LOST') }}
          </span>
        </p>
      </section>
      <section
        v-if="lostDeals.length > 0"
        class="rounded-lg border border-slate-200 bg-white p-4 dark:border-slate-700 dark:bg-slate-800"
      >
        <h3 class="text-sm font-semibold text-slate-800 dark:text-slate-100">
          {{ t('KANBAN.REPORTS_LOSS_REASONS') }}
        </h3>
        <ul class="mt-4 flex flex-col gap-3">
          <li
            v-for="row in lossReasons"
            :key="row.label"
            class="flex items-center gap-3"
          >
            <span
              class="w-48 shrink-0 truncate text-sm text-slate-700 dark:text-slate-200"
              :title="row.label"
            >
              {{ row.label }}
            </span>
            <div class="h-4 flex-1 rounded bg-slate-100 dark:bg-slate-700">
              <div
                class="h-4 rounded bg-rose-500"
                :style="{ width: `${row.width}%` }"
              />
            </div>
            <span
              class="w-8 shrink-0 text-right text-sm font-medium text-slate-700 dark:text-slate-200"
            >
              {{ row.count }}
            </span>
          </li>
        </ul>
      </section>
      <section
        class="rounded-lg border border-slate-200 bg-white p-4 dark:border-slate-700 dark:bg-slate-800"
      >
        <h3 class="text-sm font-semibold text-slate-800 dark:text-slate-100">
          {{ t('KANBAN.LTV_TOP_CUSTOMERS') }}
        </h3>
        <p
          v-if="customerLtv.length === 0"
          class="mt-2 text-sm text-slate-500 dark:text-slate-400"
        >
          {{ t('KANBAN.LTV_NO_DATA') }}
        </p>
        <ol v-else class="mt-4 flex flex-col gap-2">
          <li
            v-for="(row, index) in customerLtv"
            :key="row.contact_id"
            class="flex items-center gap-3 text-sm"
          >
            <span
              class="w-6 shrink-0 text-right font-medium text-slate-500 dark:text-slate-400"
            >
              {{ index + 1 }}.
            </span>
            <span class="min-w-0 flex-1 truncate text-slate-700 dark:text-slate-200">
              {{ row.name }}
            </span>
            <span class="shrink-0 text-xs text-slate-500 dark:text-slate-400">
              {{ t('KANBAN.LTV_WON_DEALS', { count: row.won_count }) }}
            </span>
            <span class="shrink-0 font-medium text-slate-900 dark:text-white">
              {{ formatBRL((row.total_in_cents || 0) / 100) }}
            </span>
          </li>
        </ol>
      </section>
    </template>
  </div>
</template>
