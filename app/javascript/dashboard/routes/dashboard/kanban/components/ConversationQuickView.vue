<script setup>
import { ref, computed, onMounted, nextTick } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { dynamicTime, shortTimestamp } from 'shared/helpers/timeHelper';
import {
  MESSAGE_TYPE,
  CONVERSATION_STATUS,
  CONVERSATION_PRIORITY,
} from 'shared/constants/messages';
import getUuid from 'widget/helpers/uuid';
import MessageApi from 'dashboard/api/inbox/message';
import ConversationApi from 'dashboard/api/inbox/conversation';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Avatar from 'dashboard/components-next/avatar/Avatar.vue';
import ChannelIcon from 'dashboard/components-next/icon/ChannelIcon.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';

const props = defineProps({
  conversation: {
    type: Object,
    required: true,
  },
  inbox: {
    type: Object,
    default: null,
  },
});

const emit = defineEmits(['close', 'board-updated', 'open-full']);

const { t } = useI18n();

const dialogRef = ref(null);
const messagesBox = ref(null);
const messages = ref([]);
const isLoadingMessages = ref(true);
const isSending = ref(false);
const isActing = ref(false);
const replyText = ref('');
const currentPriority = ref(props.conversation.priority || null);

const sender = computed(() => props.conversation.meta?.sender || {});
const contactName = computed(() => sender.value.name || '');
const inboxLabel = computed(() => props.inbox?.name || '');
const channelInbox = computed(
  () =>
    props.inbox ?? {
      channel_type: props.conversation.meta?.channel || '',
    }
);

// Prioridade igual ao painel da conversa: sem, baixa, média, alta e
// urgente (o painel usa urgente; a gaveta do negócio não tem).
const priorityOptions = [
  {
    id: null,
    label: t('CONVERSATION.PRIORITY.OPTIONS.NONE'),
    colorClass: 'text-slate-400',
  },
  {
    id: CONVERSATION_PRIORITY.LOW,
    label: t('CONVERSATION.PRIORITY.OPTIONS.LOW'),
    colorClass: 'text-emerald-500',
  },
  {
    id: CONVERSATION_PRIORITY.MEDIUM,
    label: t('CONVERSATION.PRIORITY.OPTIONS.MEDIUM'),
    colorClass: 'text-amber-500',
  },
  {
    id: CONVERSATION_PRIORITY.HIGH,
    label: t('CONVERSATION.PRIORITY.OPTIONS.HIGH'),
    colorClass: 'text-red-500',
  },
  {
    id: CONVERSATION_PRIORITY.URGENT,
    label: t('CONVERSATION.PRIORITY.OPTIONS.URGENT'),
    colorClass: 'text-purple-600',
  },
];

const messageTime = message => {
  if (!message.created_at) return '';
  return shortTimestamp(dynamicTime(message.created_at));
};

const scrollToBottom = async () => {
  await nextTick();
  if (messagesBox.value) {
    messagesBox.value.scrollTop = messagesBox.value.scrollHeight;
  }
};

// Últimas 20 mensagens, na ordem da conversa. Sem "before": o
// MessageFinder devolve as mais recentes, já em ordem cronológica.
const loadMessages = async () => {
  isLoadingMessages.value = true;
  try {
    const { data } = await MessageApi.getPreviousMessages({
      conversationId: props.conversation.id,
    });
    const payload = data?.payload || [];
    messages.value = payload
      .filter(
        message =>
          message.message_type !== MESSAGE_TYPE.ACTIVITY &&
          !message.private &&
          (message.content || '').trim()
      )
      .sort((a, b) => {
        const timeDiff =
          new Date(a.created_at).getTime() - new Date(b.created_at).getTime();
        return timeDiff !== 0 ? timeDiff : a.id - b.id;
      });
    scrollToBottom();
  } catch (error) {
    useAlert(t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_LOAD_ERROR'));
  } finally {
    isLoadingMessages.value = false;
  }
};

const sendReply = async () => {
  const text = replyText.value.trim();
  if (!text || isSending.value) return;
  isSending.value = true;
  try {
    // Mensagem do agente: o servidor marca como enviada (outgoing)
    // porque quem envia é o usuário logado. Mesmo payload do painel.
    const { data } = await MessageApi.create({
      conversationId: props.conversation.id,
      message: text,
      private: false,
      echo_id: getUuid(),
    });
    if (data?.id) messages.value = [...messages.value, data];
    replyText.value = '';
    emit('board-updated');
    scrollToBottom();
  } catch (error) {
    useAlert(t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_SEND_ERROR'));
  } finally {
    isSending.value = false;
  }
};

const closeDialog = () => {
  dialogRef.value?.close?.();
};

const changeStatus = async status => {
  if (isActing.value) return;
  isActing.value = true;
  try {
    await ConversationApi.toggleStatus({
      conversationId: props.conversation.id,
      status,
    });
    closeDialog();
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  } finally {
    isActing.value = false;
  }
};

const setPriority = async option => {
  if (option.id === currentPriority.value) return;
  try {
    await ConversationApi.togglePriority({
      conversationId: props.conversation.id,
      priority: option.id,
    });
    currentPriority.value = option.id;
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  }
};

onMounted(() => {
  dialogRef.value?.open?.();
  // Lida ao abrir: a bolinha de não lidas some quando o quadro
  // recarregar ao fechar. Ler fora daqui zera no servidor.
  ConversationApi.markMessageRead({ id: props.conversation.id }).catch(
    () => {}
  );
  loadMessages();
});
</script>

<template>
  <Dialog
    ref="dialogRef"
    type="edit"
    width="2xl"
    :overflow-y-auto="true"
    :show-cancel-button="false"
    :show-confirm-button="false"
    @close="$emit('close')"
  >
    <div class="flex max-h-[70dvh] flex-col gap-3">
      <div class="flex items-center gap-2.5">
        <!-- Sem foto não mostra nada: sem círculo e sem iniciais, como no
          card do negócio e no card da conversa. -->
        <Avatar
          v-if="sender.thumbnail"
          :name="contactName"
          :src="sender.thumbnail"
          :size="40"
          rounded-full
        />
        <div class="min-w-0 flex-1">
          <h3 class="truncate text-base font-semibold text-slate-900 dark:text-white">
            {{ contactName }}
          </h3>
          <div
            v-if="inboxLabel"
            class="mt-0.5 flex items-center gap-1 text-xs text-slate-500 dark:text-slate-400"
          >
            <ChannelIcon
              :inbox="channelInbox"
              use-brand-icon
              class="size-3.5 shrink-0 text-slate-500 dark:text-slate-400"
            />
            <span class="truncate">
              {{
                t('KANBAN.CONVERSATION_KANBAN_FROM', { channel: inboxLabel })
              }}
            </span>
          </div>
        </div>
        <button
          type="button"
          :title="t('KANBAN.CLOSE')"
          class="shrink-0 rounded-lg p-1.5 text-slate-500 hover:bg-slate-100 dark:text-slate-300 dark:hover:bg-slate-700"
          @click="closeDialog"
        >
          <span class="i-lucide-x size-5" />
        </button>
      </div>

      <div class="flex flex-wrap items-center gap-1">
        <span class="mr-1 text-xs font-medium text-slate-500 dark:text-slate-400">
          {{ t('KANBAN.PRIORITY') }}
        </span>
        <button
          v-for="option in priorityOptions"
          :key="option.label"
          type="button"
          :title="option.label"
          class="rounded-lg p-1.5 hover:bg-slate-100 dark:hover:bg-slate-700"
          :class="
            currentPriority === option.id
              ? 'bg-slate-100 ring-1 ring-slate-300 dark:bg-slate-700 dark:ring-slate-500'
              : ''
          "
          @click="setPriority(option)"
        >
          <span class="i-lucide-flag size-4" :class="option.colorClass" />
        </button>
      </div>

      <div
        ref="messagesBox"
        class="flex min-h-0 flex-1 flex-col gap-2 overflow-y-auto rounded-lg bg-slate-50 p-3 dark:bg-slate-900/60"
      >
        <div
          v-if="isLoadingMessages"
          class="flex flex-1 items-center justify-center"
        >
          <Spinner />
        </div>
        <p
          v-else-if="messages.length === 0"
          class="py-6 text-center text-sm text-slate-400 dark:text-slate-500"
        >
          {{ t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_NO_MESSAGES') }}
        </p>
        <div
          v-for="message in messages"
          :key="message.id"
          class="flex"
          :class="
            message.message_type === MESSAGE_TYPE.OUTGOING
              ? 'justify-end'
              : 'justify-start'
          "
        >
          <div
            class="max-w-[85%] rounded-lg px-3 py-2 text-sm"
            :class="
              message.message_type === MESSAGE_TYPE.OUTGOING
                ? 'bg-violet-500 text-white'
                : 'bg-white text-slate-800 shadow-sm dark:bg-slate-700 dark:text-slate-100'
            "
          >
            <p class="whitespace-pre-wrap break-words">
              {{ message.content }}
            </p>
            <p
              class="mt-0.5 text-right text-[11px]"
              :class="
                message.message_type === MESSAGE_TYPE.OUTGOING
                  ? 'text-violet-100'
                  : 'text-slate-400 dark:text-slate-500'
              "
            >
              {{ messageTime(message) }}
            </p>
          </div>
        </div>
      </div>

      <div class="flex items-end gap-2">
        <textarea
          v-model="replyText"
          rows="2"
          :placeholder="
            t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_REPLY_PLACEHOLDER')
          "
          class="min-w-0 flex-1 resize-none rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
          @keydown.enter.exact.prevent="sendReply"
        />
        <button
          type="button"
          :disabled="!replyText.trim() || isSending"
          class="flex shrink-0 items-center gap-1.5 rounded-lg bg-woot-500 px-3 py-2 text-sm font-medium text-white hover:bg-woot-600 disabled:opacity-50"
          @click="sendReply"
        >
          <span class="i-lucide-send-horizontal size-4" />
          {{ t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_SEND') }}
        </button>
      </div>

      <div
        class="flex flex-wrap gap-2 border-t border-slate-200 pt-3 dark:border-slate-700"
      >
        <button
          type="button"
          class="flex items-center gap-1.5 rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm font-medium text-slate-700 hover:bg-slate-50 dark:border-slate-600 dark:bg-slate-800 dark:text-slate-200 dark:hover:bg-slate-700"
          @click="$emit('open-full', conversation)"
        >
          <span class="i-lucide-arrow-up-right size-4" />
          {{ t('KANBAN.OPEN_CONVERSATION') }}
        </button>
        <button
          type="button"
          :disabled="isActing"
          class="flex items-center gap-1.5 rounded-lg bg-emerald-600 px-3 py-2 text-sm font-medium text-white hover:bg-emerald-700 disabled:opacity-50"
          @click="changeStatus(CONVERSATION_STATUS.RESOLVED)"
        >
          <span class="i-lucide-check size-4" />
          {{ t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_RESOLVE') }}
        </button>
        <button
          type="button"
          :disabled="isActing"
          class="flex items-center gap-1.5 rounded-lg border border-amber-400 bg-white px-3 py-2 text-sm font-medium text-amber-700 hover:bg-amber-50 dark:border-amber-600 dark:bg-slate-800 dark:text-amber-300 dark:hover:bg-slate-700"
          @click="changeStatus(CONVERSATION_STATUS.PENDING)"
        >
          <span class="i-lucide-clock size-4" />
          {{ t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_MARK_PENDING') }}
        </button>
      </div>
    </div>
  </Dialog>
</template>
