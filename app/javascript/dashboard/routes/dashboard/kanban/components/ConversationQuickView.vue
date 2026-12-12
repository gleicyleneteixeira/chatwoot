<script setup>
import {
  ref,
  computed,
  onMounted,
  nextTick,
  defineAsyncComponent,
} from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore } from 'vuex';
import { vOnClickOutside } from '@vueuse/components';
import { useAlert } from 'dashboard/composables';
import { dynamicTime, shortTimestamp } from 'shared/helpers/timeHelper';
import {
  MESSAGE_TYPE,
  CONVERSATION_STATUS,
  CONVERSATION_PRIORITY,
  AUDIO_FORMATS,
} from 'shared/constants/messages';
import getUuid from 'widget/helpers/uuid';
import MessageApi from 'dashboard/api/inbox/message';
import ConversationApi from 'dashboard/api/inbox/conversation';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Avatar from 'dashboard/components-next/avatar/Avatar.vue';
import ChannelIcon from 'dashboard/components-next/icon/ChannelIcon.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import AudioRecorder from 'dashboard/components/widgets/WootWriter/AudioRecorder.vue';
import StickerPickerDialog from 'dashboard/components-next/whatsapp/StickerPickerDialog.vue';

const EmojiIconPicker = defineAsyncComponent(
  () =>
    import('dashboard/components-next/emoji-icon-picker/EmojiIconPicker.vue')
);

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
const store = useStore();

// Configuração global do Super Admin (custom_branding ->
// CONVERSATION_STYLE_CSS): a tela da conversa aplica esse valor na lista
// de mensagens (MessagesView.vue). Ligar o mesmo valor aqui faz o fundo
// que ela configurou valer também na tela suspensa, e as duas mudam
// juntas quando ela trocar a imagem lá.
const globalConfig = computed(() => store.getters['globalConfig/get'] || {});

const dialogRef = ref(null);
const messagesBox = ref(null);
const replyTextarea = ref(null);
const fileInput = ref(null);
const messages = ref([]);
const isLoadingMessages = ref(true);
const isSending = ref(false);
const isActing = ref(false);
const replyText = ref('');
const currentPriority = ref(props.conversation.priority || null);
const currentStatus = ref(
  props.conversation.status || CONVERSATION_STATUS.OPEN
);

const sender = computed(() => props.conversation.meta?.sender || {});
const contactName = computed(() => sender.value.name || '');
const inboxLabel = computed(() => props.inbox?.name || '');
const channelInbox = computed(
  () =>
    props.inbox ?? {
      channel_type: props.conversation.meta?.channel || '',
    }
);

// Contato (item 4): mesmo padrão da seção "Contato" do DealModal/DealDrawer
// (imagem 130) — telefone + atributos preenchidos com nome de exibição.
// Os dados já vêm no payload da conversa (meta.sender), sem nova chamada.
const contactAttributeDefinitions = computed(
  () => store.getters['attributes/getContactAttributes'] || []
);

const filledContactAttributes = computed(() => {
  const customAttributes = sender.value?.custom_attributes || {};
  return Object.entries(customAttributes)
    .filter(
      ([, value]) => value !== '' && value !== null && value !== undefined
    )
    .map(([key, value]) => {
      const definition = contactAttributeDefinitions.value.find(
        item => item.attributeKey === key
      );
      return {
        key,
        label: definition?.attributeDisplayName || key,
        value: Array.isArray(value) ? value.join(', ') : value,
      };
    });
});

// Sem telefone e sem atributo preenchido, a seção nem aparece.
const hasContactDetails = computed(
  () =>
    !!sender.value?.phone_number || filledContactAttributes.value.length > 0
);

// Clicar no ícone copia o valor (telefone ou atributo) para a área de
// transferência; o ícone vira um ✓ por 1,5s para confirmar.
const copiedContactKey = ref(null);

const copyContactValue = async (key, value) => {
  if (!value || !navigator?.clipboard) return;
  try {
    await navigator.clipboard.writeText(String(value));
    copiedContactKey.value = key;
    setTimeout(() => {
      if (copiedContactKey.value === key) copiedContactKey.value = null;
    }, 1500);
  } catch {
    // Sem acesso à área de transferência; o valor continua visível.
  }
};

// Prioridade compacta (item 1): uma só bandeira com a prioridade atual
// (cinza = sem prioridade) + setinha abre o menu. O texto "Prioridade"
// saiu; o nível aparece no tooltip ao passar o mouse.
const priorityOptions = [
  {
    id: null,
    label: t('CONVERSATION.PRIORITY.OPTIONS.NONE'),
    colorClass: 'text-slate-400',
    tooltipKey:
      'KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_PRIORITY_TOOLTIP_NONE',
  },
  {
    id: CONVERSATION_PRIORITY.LOW,
    label: t('CONVERSATION.PRIORITY.OPTIONS.LOW'),
    colorClass: 'text-emerald-500',
    tooltipKey:
      'KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_PRIORITY_TOOLTIP_LOW',
  },
  {
    id: CONVERSATION_PRIORITY.MEDIUM,
    label: t('CONVERSATION.PRIORITY.OPTIONS.MEDIUM'),
    colorClass: 'text-amber-500',
    tooltipKey:
      'KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_PRIORITY_TOOLTIP_MEDIUM',
  },
  {
    id: CONVERSATION_PRIORITY.HIGH,
    label: t('CONVERSATION.PRIORITY.OPTIONS.HIGH'),
    colorClass: 'text-red-500',
    tooltipKey:
      'KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_PRIORITY_TOOLTIP_HIGH',
  },
  {
    id: CONVERSATION_PRIORITY.URGENT,
    label: t('CONVERSATION.PRIORITY.OPTIONS.URGENT'),
    colorClass: 'text-purple-600',
    tooltipKey:
      'KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_PRIORITY_TOOLTIP_URGENT',
  },
];

const currentPriorityOption = computed(
  () =>
    priorityOptions.find(option => option.id === currentPriority.value) ||
    priorityOptions[0]
);
const showPriorityMenu = ref(false);

// Ações de status em um só controle (item 2): o botão mostra o status
// atual e a setinha abre o menu com as três ações de antes.
const statusLabelKey = computed(() => {
  if (currentStatus.value === CONVERSATION_STATUS.RESOLVED) {
    return 'KANBAN.CONVERSATION_KANBAN_RESOLVED';
  }
  if (currentStatus.value === CONVERSATION_STATUS.PENDING) {
    return 'KANBAN.CONVERSATION_KANBAN_PENDING';
  }
  return 'KANBAN.CONVERSATION_KANBAN_OPEN';
});
const showStatusMenu = ref(false);

// Compositor (item 3): mesmas peças do ReplyBox — emoji, anexo, áudio e
// figurinha — e nota privada. O ReplyBox inteiro não cabe aqui (ele depende
// do currentChat da store, que o quadro não define), então cada recurso
// entra com o componente real que o ReplyBox usa.
const isPrivate = ref(false);
const attachedFiles = ref([]);
const recordedAudio = ref(null);
const isRecordingAudio = ref(false);
const showEmojiPicker = ref(false);
const showStickerPicker = ref(false);

const inboxProvider = computed(() => props.inbox?.provider || '');
const channelType = computed(() => channelInbox.value.channel_type || '');
const isAWhatsAppChannel = computed(
  () => channelType.value === 'Channel::Whatsapp'
);
const isAWhatsAppCloudChannel = computed(
  () => isAWhatsAppChannel.value && inboxProvider.value === 'whatsapp_cloud'
);
const isAUnoapiChannel = computed(
  () => isAWhatsAppChannel.value && inboxProvider.value === 'unoapi'
);
const isAPIInbox = computed(() => channelType.value === 'Channel::Api');

// Formato do áudio igual ao ReplyBox: nuvem do WhatsApp grava em OGG,
// WhatsApp/Telegram/NotificaMe/API em MP3, o resto em WAV.
const audioRecordFormat = computed(() => {
  if (isAWhatsAppCloudChannel.value) return AUDIO_FORMATS.OGG;
  if (
    isAWhatsAppChannel.value ||
    channelType.value === 'Channel::Telegram' ||
    channelType.value === 'Channel::NotificaMe'
  ) {
    return AUDIO_FORMATS.MP3;
  }
  if (isAPIInbox.value) return AUDIO_FORMATS.MP3;
  return AUDIO_FORMATS.WAV;
});

// Áudio e figurinha seguem as mesmas regras do ReplyBox: sem áudio em nota
// privada nem em Line/TikTok; figurinha só em WhatsApp Cloud/Unoapi.
const showAudioRecorder = computed(
  () =>
    !isPrivate.value &&
    channelType.value !== 'Channel::Line' &&
    channelType.value !== 'Channel::TiktokLite'
);
const showStickerButton = computed(
  () =>
    (isAWhatsAppCloudChannel.value || isAUnoapiChannel.value) &&
    !isPrivate.value
);

const canSend = computed(
  () =>
    !!replyText.value.trim() ||
    attachedFiles.value.length > 0 ||
    !!recordedAudio.value
);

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

// Bolhas com as MESMAS classes da tela da conversa
// (components-next/message/bubbles/Base.vue): a cor vem do tema/paleta da
// conta, nunca fixada aqui — o roxo era hardcoded pela 131.
const isOutgoingMessage = message =>
  message.private ||
  message.message_type === MESSAGE_TYPE.OUTGOING ||
  message.message_type === MESSAGE_TYPE.TEMPLATE;

const bubbleClasses = message => {
  if (message.private) {
    return 'bg-n-solid-amber text-n-amber-12 right-bubble rounded-xl ltr:rounded-br-sm rtl:rounded-bl-sm';
  }
  if (message.message_type === MESSAGE_TYPE.TEMPLATE) {
    return 'bg-n-solid-iris right-bubble rounded-xl ltr:rounded-br-sm rtl:rounded-bl-sm';
  }
  if (message.message_type === MESSAGE_TYPE.OUTGOING) {
    return 'bg-n-solid-blue text-n-slate-12 right-bubble rounded-xl ltr:rounded-br-sm rtl:rounded-bl-sm';
  }
  return 'bg-n-blue-2 text-n-blue-12 border border-n-blue-4 left-bubble rounded-xl ltr:rounded-bl-sm rtl:rounded-br-sm';
};

const messageTimeClass = message =>
  message.private ? 'text-n-amber-12/50' : 'text-n-slate-11';

// Últimas 20 mensagens, na ordem da conversa. Sem "before": o
// MessageFinder devolve as mais recentes, já em ordem cronológica.
// Notas privadas entram na lista (antes eram filtradas) para a nota
// enviada não sumir da vista; mensagens só de anexo/figurinha também.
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
          ((message.content || '').trim() ||
            message.attachments?.length ||
            message.content_attributes?.sticker_url)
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
  if (!canSend.value || isSending.value) return;
  isSending.value = true;
  try {
    // Mensagem do agente: o servidor marca como enviada (outgoing)
    // porque quem envia é o usuário logado. Mesmo payload do painel.
    const files = [
      ...attachedFiles.value,
      ...(recordedAudio.value?.file ? [recordedAudio.value.file] : []),
    ];
    const { data } = await MessageApi.create({
      conversationId: props.conversation.id,
      message: replyText.value.trim(),
      private: isPrivate.value,
      files,
      isVoiceMessage: !!recordedAudio.value,
      echo_id: getUuid(),
    });
    if (data?.id) messages.value = [...messages.value, data];
    replyText.value = '';
    attachedFiles.value = [];
    recordedAudio.value = null;
    emit('board-updated');
    scrollToBottom();
  } catch (error) {
    useAlert(t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_SEND_ERROR'));
  } finally {
    isSending.value = false;
  }
};

const onFilesSelected = event => {
  const files = [...(event.target.files || [])];
  if (files.length) attachedFiles.value = [...attachedFiles.value, ...files];
  event.target.value = '';
};

const removeAttachedFile = index => {
  attachedFiles.value = attachedFiles.value.filter((_, i) => i !== index);
};

const removeRecordedAudio = () => {
  recordedAudio.value = null;
};

const onEmojiSelect = ({ value }) => {
  const emoji = value || '';
  const textarea = replyTextarea.value;
  if (!textarea) {
    replyText.value += emoji;
    return;
  }
  const start = textarea.selectionStart ?? replyText.value.length;
  const end = textarea.selectionEnd ?? replyText.value.length;
  replyText.value =
    replyText.value.slice(0, start) + emoji + replyText.value.slice(end);
  nextTick(() => {
    textarea.focus();
    textarea.selectionStart = textarea.selectionEnd = start + emoji.length;
  });
};

const onFinishRecorder = file => {
  if (!file) return;
  recordedAudio.value = { ...file, isRecordedAudio: true };
  isRecordingAudio.value = false;
};

const onAudioRecorderError = () => {
  isRecordingAudio.value = false;
  useAlert(t('CONVERSATION.REPLYBOX.TIP_AUDIORECORDER_ERROR'));
};

const sendSticker = async sticker => {
  showStickerPicker.value = false;
  try {
    const { data } = await MessageApi.create({
      conversationId: props.conversation.id,
      message: '',
      contentType: 'sticker',
      contentAttributes: {
        sticker_id: sticker.id,
        sticker_url: sticker.file_url,
      },
      private: false,
      echo_id: getUuid(),
    });
    if (data?.id) messages.value = [...messages.value, data];
    emit('board-updated');
    scrollToBottom();
  } catch (error) {
    useAlert(t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_SEND_ERROR'));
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
    currentStatus.value = status;
    closeDialog();
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  } finally {
    isActing.value = false;
  }
};

const setPriority = async option => {
  showPriorityMenu.value = false;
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
  if (contactAttributeDefinitions.value.length === 0) {
    store.dispatch('attributes/get');
  }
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

      <!-- Contato: mesmo padrão da 130 — telefone + atributos preenchidos,
        com cópia. Some quando não há nada preenchido. -->
      <div
        v-if="hasContactDetails"
        class="flex flex-col gap-1.5 border-t border-slate-200 pt-3 dark:border-slate-700"
      >
        <h3 class="text-sm font-semibold text-slate-800 dark:text-slate-100">
          {{ t('KANBAN.CONTACT') }}
        </h3>
        <dl class="flex flex-col gap-1.5">
          <div
            v-if="sender.phone_number"
            class="flex items-baseline gap-2 text-sm"
          >
            <dt
              class="w-24 shrink-0 text-xs text-slate-500 dark:text-slate-400"
            >
              {{ t('KANBAN.CONTACT_PHONE') }}
            </dt>
            <dd
              class="min-w-0 break-words text-slate-800 dark:text-slate-100"
            >
              {{ sender.phone_number }}
            </dd>
            <button
              type="button"
              class="shrink-0 text-slate-400 hover:text-slate-600 dark:text-slate-500 dark:hover:text-slate-300"
              :title="
                copiedContactKey === 'phone'
                  ? t('KANBAN.COPIED')
                  : t('KANBAN.COPY_VALUE')
              "
              @click="copyContactValue('phone', sender.phone_number)"
            >
              <span
                :class="
                  copiedContactKey === 'phone'
                    ? 'i-lucide-check'
                    : 'i-lucide-copy'
                "
              />
            </button>
          </div>
          <div
            v-for="attribute in filledContactAttributes"
            :key="attribute.key"
            class="flex items-baseline gap-2 text-sm"
          >
            <dt
              class="w-24 shrink-0 truncate text-xs text-slate-500 dark:text-slate-400"
              :title="attribute.label"
            >
              {{ attribute.label }}
            </dt>
            <dd
              class="min-w-0 break-words text-slate-800 dark:text-slate-100"
            >
              {{ attribute.value }}
            </dd>
            <button
              type="button"
              class="shrink-0 text-slate-400 hover:text-slate-600 dark:text-slate-500 dark:hover:text-slate-300"
              :title="
                copiedContactKey === attribute.key
                  ? t('KANBAN.COPIED')
                  : t('KANBAN.COPY_VALUE')
              "
              @click="copyContactValue(attribute.key, attribute.value)"
            >
              <span
                :class="
                  copiedContactKey === attribute.key
                    ? 'i-lucide-check'
                    : 'i-lucide-copy'
                "
              />
            </button>
          </div>
        </dl>
      </div>

      <!-- Prioridade compacta: uma bandeira + setinha; o menu escolhe o
        nível. Sem o texto "Prioridade" na frente. -->
      <div
        class="relative"
        v-on-click-outside="() => (showPriorityMenu = false)"
        @keydown.esc="showPriorityMenu = false"
      >
        <button
          type="button"
          :title="t(currentPriorityOption.tooltipKey)"
          class="flex items-center gap-0.5 rounded-lg p-1.5 hover:bg-slate-100 dark:hover:bg-slate-700"
          @click="showPriorityMenu = !showPriorityMenu"
        >
          <span
            class="i-lucide-flag size-4"
            :class="currentPriorityOption.colorClass"
          />
          <span
            class="i-lucide-chevron-down size-3.5 shrink-0 text-slate-400 transition-transform"
            :class="showPriorityMenu ? 'rotate-180' : ''"
          />
        </button>
        <ul
          v-if="showPriorityMenu"
          class="absolute left-0 z-20 mt-1 w-48 rounded-lg border border-slate-200 bg-white py-1 shadow-lg dark:border-slate-700 dark:bg-slate-800"
        >
          <li v-for="option in priorityOptions" :key="option.label">
            <button
              type="button"
              class="flex w-full items-center justify-between gap-2 px-3 py-2 text-left text-sm text-slate-700 hover:bg-slate-100 dark:text-slate-200 dark:hover:bg-slate-700"
              @click="setPriority(option)"
            >
              <span class="flex items-center gap-2">
                <span
                  class="i-lucide-flag size-4"
                  :class="option.colorClass"
                />
                {{ option.label }}
              </span>
              <span
                v-if="currentPriority === option.id"
                class="i-lucide-check size-4 shrink-0 text-violet-500"
              />
            </button>
          </li>
        </ul>
      </div>

      <!-- Lista de mensagens: mesma fonte da tela da conversa. O
        :style aplica o CONVERSATION_STYLE_CSS (Super Admin >
        custom_branding), então o fundo que ela configurou aparece aqui
        também. Sem esse estilo, nenhum fundo é fixado aqui. -->
      <div
        ref="messagesBox"
        class="conversation-panel flex min-h-0 flex-1 flex-col gap-2 overflow-y-auto rounded-lg p-3"
        :style="globalConfig.conversationStyleCss"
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
          :class="isOutgoingMessage(message) ? 'justify-end' : 'justify-start'"
        >
          <div
            class="max-w-[85%] rounded-lg px-3 py-2 text-sm"
            :class="bubbleClasses(message)"
          >
            <p
              v-if="(message.content || '').trim()"
              class="whitespace-pre-wrap break-words"
            >
              {{ message.content }}
            </p>
            <img
              v-if="message.content_attributes?.sticker_url"
              :src="message.content_attributes.sticker_url"
              :alt="t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_STICKER')"
              class="mt-1 w-32 rounded-lg"
            />
            <template
              v-for="attachment in message.attachments || []"
              :key="attachment.id"
            >
              <img
                v-if="attachment.file_type === 'image'"
                :src="attachment.data_url"
                class="mt-1 max-w-full rounded-lg"
              />
              <video
                v-else-if="attachment.file_type === 'video'"
                :src="attachment.data_url"
                controls
                class="mt-1 max-w-full rounded-lg"
              />
              <audio
                v-else-if="attachment.file_type === 'audio'"
                :src="attachment.data_url"
                controls
                class="mt-1 w-full"
              />
              <a
                v-else-if="attachment.data_url"
                :href="attachment.data_url"
                target="_blank"
                rel="noopener noreferrer"
                class="mt-1 flex items-center gap-1.5 underline"
              >
                <span class="i-lucide-paperclip size-3.5 shrink-0" />
                {{ attachment.extension || attachment.file_type }}
              </a>
            </template>
            <p
              class="mt-0.5 flex items-center justify-end gap-1 text-right text-[11px]"
              :class="messageTimeClass(message)"
            >
              <span v-if="message.private" class="i-lucide-lock size-3" />
              {{ messageTime(message) }}
            </p>
          </div>
        </div>
      </div>

      <!-- Compositor completo: texto + emoji, anexo, áudio, figurinha e
        nota privada — as mesmas peças do ReplyBox. -->
      <div class="flex flex-col gap-2">
        <AudioRecorder
          v-if="isRecordingAudio"
          :audio-record-format="audioRecordFormat"
          :height="32"
          @finish-record="onFinishRecorder"
          @record-error="onAudioRecorderError"
        />
        <div
          v-if="attachedFiles.length || recordedAudio"
          class="flex flex-wrap gap-1.5"
        >
          <span
            v-for="(file, index) in attachedFiles"
            :key="`${file.name}-${index}`"
            class="flex items-center gap-1 rounded-full bg-slate-100 px-2 py-1 text-xs text-slate-700 dark:bg-slate-700 dark:text-slate-200"
          >
            <span class="i-lucide-paperclip size-3.5 shrink-0" />
            <span class="max-w-40 truncate">{{ file.name }}</span>
            <button
              type="button"
              :title="
                t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_REMOVE_ATTACHMENT')
              "
              class="shrink-0 text-slate-400 hover:text-slate-600 dark:text-slate-500 dark:hover:text-slate-200"
              @click="removeAttachedFile(index)"
            >
              <span class="i-lucide-x size-3.5" />
            </button>
          </span>
          <span
            v-if="recordedAudio"
            class="flex items-center gap-1 rounded-full bg-slate-100 px-2 py-1 text-xs text-slate-700 dark:bg-slate-700 dark:text-slate-200"
          >
            <span class="i-lucide-mic size-3.5 shrink-0" />
            {{ t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_RECORDED_AUDIO') }}
            <button
              type="button"
              :title="
                t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_REMOVE_ATTACHMENT')
              "
              class="shrink-0 text-slate-400 hover:text-slate-600 dark:text-slate-500 dark:hover:text-slate-200"
              @click="removeRecordedAudio"
            >
              <span class="i-lucide-x size-3.5" />
            </button>
          </span>
        </div>
        <textarea
          ref="replyTextarea"
          v-model="replyText"
          rows="2"
          :placeholder="
            t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_REPLY_PLACEHOLDER')
          "
          class="min-w-0 resize-none rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
          @keydown.enter.exact.prevent="sendReply"
        />
        <div class="flex items-center gap-1">
          <div
            class="relative"
            v-on-click-outside="() => (showEmojiPicker = false)"
          >
            <button
              type="button"
              :title="t('CONVERSATION.REPLYBOX.TIP_EMOJI_ICON')"
              class="rounded-lg p-1.5 text-slate-500 hover:bg-slate-100 dark:text-slate-300 dark:hover:bg-slate-700"
              @click="showEmojiPicker = !showEmojiPicker"
            >
              <span class="i-lucide-smile size-5" />
            </button>
            <EmojiIconPicker
              v-if="showEmojiPicker"
              mode="emoji"
              class="absolute bottom-full left-0 z-20 mb-2"
              @select="onEmojiSelect"
            />
          </div>
          <button
            type="button"
            :title="t('CONVERSATION.REPLYBOX.TIP_ATTACH_ICON')"
            class="rounded-lg p-1.5 text-slate-500 hover:bg-slate-100 dark:text-slate-300 dark:hover:bg-slate-700"
            @click="fileInput?.click()"
          >
            <span class="i-lucide-paperclip size-5" />
          </button>
          <button
            v-if="showAudioRecorder"
            type="button"
            :title="t('CONVERSATION.REPLYBOX.TIP_AUDIORECORDER_ICON')"
            class="rounded-lg p-1.5 text-slate-500 hover:bg-slate-100 dark:text-slate-300 dark:hover:bg-slate-700"
            :class="
              isRecordingAudio
                ? 'bg-red-100 text-red-600 dark:bg-red-900/40 dark:text-red-300'
                : ''
            "
            @click="isRecordingAudio = !isRecordingAudio"
          >
            <span class="i-lucide-mic size-5" />
          </button>
          <button
            v-if="showStickerButton"
            type="button"
            :title="t('CONVERSATION.REPLYBOX.TIP_STICKER_ICON')"
            class="rounded-lg p-1.5 text-slate-500 hover:bg-slate-100 dark:text-slate-300 dark:hover:bg-slate-700"
            @click="showStickerPicker = true"
          >
            <span class="i-lucide-sticker size-5" />
          </button>
          <button
            type="button"
            :title="t('CONVERSATION.REPLYBOX.PRIVATE_NOTE')"
            class="rounded-lg p-1.5 hover:bg-slate-100 dark:hover:bg-slate-700"
            :class="
              isPrivate
                ? 'bg-amber-100 text-amber-700 dark:bg-amber-900/40 dark:text-amber-300'
                : 'text-slate-500 dark:text-slate-300'
            "
            @click="isPrivate = !isPrivate"
          >
            <span class="i-lucide-lock size-5" />
          </button>
          <div class="flex-1" />
          <button
            type="button"
            :disabled="!canSend || isSending"
            class="flex shrink-0 items-center gap-1.5 rounded-lg px-3 py-2 text-sm font-medium text-white disabled:opacity-50"
            :class="
              isPrivate
                ? 'bg-amber-600 hover:bg-amber-700'
                : 'bg-woot-500 hover:bg-woot-600'
            "
            @click="sendReply"
          >
            <span class="i-lucide-send-horizontal size-4" />
            {{ t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_SEND') }}
          </button>
        </div>
        <input
          ref="fileInput"
          type="file"
          multiple
          class="hidden"
          @change="onFilesSelected"
        />
      </div>

      <!-- Status em um só controle: mostra o status atual; a setinha abre
        o menu com Abrir conversa, Encerrar e Marcar como pendente. -->
      <div
        class="flex flex-wrap gap-2 border-t border-slate-200 pt-3 dark:border-slate-700"
      >
        <div
          class="relative"
          v-on-click-outside="() => (showStatusMenu = false)"
          @keydown.esc="showStatusMenu = false"
        >
          <button
            type="button"
            class="flex items-center gap-1.5 rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm font-medium text-slate-700 hover:bg-slate-50 dark:border-slate-600 dark:bg-slate-800 dark:text-slate-200 dark:hover:bg-slate-700"
            @click="showStatusMenu = !showStatusMenu"
          >
            {{ t(statusLabelKey) }}
            <span
              class="i-lucide-chevron-down size-4 shrink-0 transition-transform"
              :class="showStatusMenu ? 'rotate-180' : ''"
            />
          </button>
          <ul
            v-if="showStatusMenu"
            class="absolute bottom-full left-0 z-20 mb-1 w-56 rounded-lg border border-slate-200 bg-white py-1 shadow-lg dark:border-slate-700 dark:bg-slate-800"
          >
            <li>
              <button
                type="button"
                class="flex w-full items-center gap-2 px-3 py-2 text-left text-sm text-slate-700 hover:bg-slate-100 dark:text-slate-200 dark:hover:bg-slate-700"
                @click="$emit('open-full', conversation)"
              >
                <span class="i-lucide-arrow-up-right size-4 shrink-0" />
                {{ t('KANBAN.OPEN_CONVERSATION') }}
              </button>
            </li>
            <li>
              <button
                type="button"
                :disabled="isActing"
                class="flex w-full items-center gap-2 px-3 py-2 text-left text-sm text-slate-700 hover:bg-slate-100 disabled:opacity-50 dark:text-slate-200 dark:hover:bg-slate-700"
                @click="changeStatus(CONVERSATION_STATUS.RESOLVED)"
              >
                <span class="i-lucide-check size-4 shrink-0 text-emerald-600" />
                {{ t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_RESOLVE') }}
              </button>
            </li>
            <li>
              <button
                type="button"
                :disabled="isActing"
                class="flex w-full items-center gap-2 px-3 py-2 text-left text-sm text-slate-700 hover:bg-slate-100 disabled:opacity-50 dark:text-slate-200 dark:hover:bg-slate-700"
                @click="changeStatus(CONVERSATION_STATUS.PENDING)"
              >
                <span class="i-lucide-clock size-4 shrink-0 text-amber-600" />
                {{
                  t('KANBAN.CONVERSATION_KANBAN_QUICK_VIEW_MARK_PENDING')
                }}
              </button>
            </li>
          </ul>
        </div>
      </div>
    </div>
    <StickerPickerDialog
      :show="showStickerPicker"
      :inbox-id="Number(props.conversation.inbox_id || props.inbox?.id)"
      @close="showStickerPicker = false"
      @send="sendSticker"
    />
  </Dialog>
</template>
