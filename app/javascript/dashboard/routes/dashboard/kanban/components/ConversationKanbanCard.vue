<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { getInboxIconByType } from 'dashboard/helper/inbox';
import { dynamicTime, shortTimestamp } from 'shared/helpers/timeHelper';
import Avatar from 'dashboard/components-next/avatar/Avatar.vue';
import Icon from 'dashboard/components-next/icon/Icon.vue';

const props = defineProps({
  conversation: {
    type: Object,
    required: true,
  },
  inbox: {
    type: Object,
    default: null,
  },
  accountLabels: {
    type: Array,
    default: () => [],
  },
  selected: {
    type: Boolean,
    default: false,
  },
});

const emit = defineEmits(['open', 'toggle-select']);

const { t } = useI18n();

const sender = computed(() => props.conversation.meta?.sender || {});
const contactName = computed(() => sender.value.name || '');
const lastMessage = computed(
  () => props.conversation.messages?.[0]?.content || ''
);
const assigneeName = computed(
  () =>
    props.conversation.meta?.assignee?.name ||
    t('KANBAN.CONVERSATION_KANBAN_NO_ASSIGNEE')
);
const lastActivityAt = computed(() => {
  const timestamp =
    props.conversation.timestamp || props.conversation.last_activity_at;
  return timestamp ? shortTimestamp(dynamicTime(timestamp)) : '';
});
const inboxIcon = computed(() => {
  const channelType =
    props.inbox?.channel_type || props.conversation.meta?.channel || '';
  return getInboxIconByType(channelType, props.inbox?.medium);
});
const labelColor = title => {
  const found = (props.accountLabels || []).find(
    label => label.title === title
  );
  return found?.color || '#94a3b8';
};
</script>

<template>
  <div
    role="button"
    tabindex="0"
    class="cursor-pointer rounded-xl border border-slate-200 bg-white p-3 shadow-sm transition hover:shadow-md dark:border-slate-700 dark:bg-slate-800"
    :class="selected ? 'ring-2 ring-violet-400 dark:ring-violet-500' : ''"
    @click="emit('open', conversation)"
    @keydown.enter="emit('open', conversation)"
  >
    <div class="flex items-start gap-2">
      <input
        type="checkbox"
        :checked="selected"
        class="mt-1 h-4 w-4 shrink-0 cursor-pointer accent-violet-500"
        :aria-label="contactName"
        @click.stop="emit('toggle-select', conversation)"
      />
      <Avatar
        :name="contactName"
        :src="sender.thumbnail"
        :size="32"
        rounded-full
      />
      <div class="min-w-0 flex-1">
        <div class="flex items-center justify-between gap-2">
          <h4 class="truncate text-sm font-semibold text-slate-900 dark:text-white">
            {{ contactName }}
          </h4>
          <span class="shrink-0 text-xs text-slate-400 dark:text-slate-500">
            {{ lastActivityAt }}
          </span>
        </div>
        <div class="mt-0.5 flex items-center gap-1 text-xs text-slate-500 dark:text-slate-400">
          <Icon :icon="inboxIcon" class="size-3.5 shrink-0" />
          <span class="truncate">{{ inbox?.name || '' }}</span>
        </div>
      </div>
    </div>
    <p
      v-if="lastMessage"
      class="mt-2 line-clamp-2 text-sm text-slate-600 dark:text-slate-300"
    >
      {{ lastMessage }}
    </p>
    <div class="mt-2 flex flex-wrap items-center gap-1.5">
      <!-- Cor da etiqueta vem do dado (cada etiqueta tem sua cor): não dá para ser classe Tailwind. -->
      <span
        v-for="label in conversation.labels || []"
        :key="label"
        class="rounded-full px-2 py-0.5 text-xs font-medium text-white"
        :style="{ backgroundColor: labelColor(label) }"
      >
        {{ label }}
      </span>
      <span
        class="ml-auto rounded-full bg-slate-100 px-2 py-0.5 text-xs text-slate-600 dark:bg-slate-700 dark:text-slate-300"
      >
        {{ assigneeName }}
      </span>
    </div>
  </div>
</template>
