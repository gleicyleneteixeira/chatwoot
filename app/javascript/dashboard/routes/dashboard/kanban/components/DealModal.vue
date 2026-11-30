<script setup>
import { ref, computed, onMounted, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore } from 'vuex';
import { debounce } from '@chatwoot/utils';
import { useAlert } from 'dashboard/composables';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import ContactAPI from 'dashboard/api/contacts';

const props = defineProps({
  deal: {
    type: Object,
    default: null,
  },
  stages: {
    type: Array,
    default: () => [],
  },
  pipelineId: {
    type: [Number, String],
    default: null,
  },
  prefilledContactId: {
    type: [Number, String],
    default: null,
  },
  prefilledConversationId: {
    type: [Number, String],
    default: null,
  },
});

const emit = defineEmits(['close', 'saved']);

const { t } = useI18n();
const store = useStore();
const dialogRef = ref(null);

const isEditing = computed(() => Boolean(props.deal?.id));
const form = ref({
  name: props.deal?.name || '',
  stage_id: props.deal?.stage_id || props.stages[0]?.id || null,
  priority_level: props.deal?.priority_level || 'none',
  status: props.deal?.status || 'open',
  amount: props.deal ? (props.deal.amount_in_cents || 0) / 100 : '',
  lost_reason: props.deal?.lost_reason || '',
  contact_id: props.deal?.contact_id || props.prefilledContactId || null,
  // O campo mostra o número da conversa que aparece na tela (display_id),
  // não o id interno — o servidor traduz antes de salvar.
  conversation_id:
    props.deal?.conversation?.display_id ||
    props.prefilledConversationId ||
    '',
});
const contactQuery = ref(props.deal?.contact?.name || '');
const selectedContactName = ref(props.deal?.contact?.name || '');
const contactResults = ref([]);
const showContactResults = ref(false);
const events = computed(() =>
  props.deal ? store.getters['kanban/getDealEvents'](props.deal.id) : []
);
const newTask = ref({ title: '', scheduled_at: '' });
const isSaving = ref(false);

const priorityOptions = [
  { value: 'none', label: t('KANBAN.PRIORITY_NONE') },
  { value: 'low', label: t('KANBAN.PRIORITY_LOW') },
  { value: 'medium', label: t('KANBAN.PRIORITY_MEDIUM') },
  { value: 'high', label: t('KANBAN.PRIORITY_HIGH') },
];

const statusOptions = [
  { value: 'open', label: t('KANBAN.STATUS_OPEN') },
  { value: 'won', label: t('KANBAN.STATUS_WON') },
  { value: 'lost', label: t('KANBAN.STATUS_LOST') },
];

onMounted(async () => {
  dialogRef.value?.open?.();
  if (isEditing.value) {
    store.dispatch('kanban/getDealEvents', props.deal.id);
    return;
  }
  if (props.prefilledContactId && !contactQuery.value) {
    try {
      const response = await ContactAPI.show(props.prefilledContactId);
      const contact = response.data.payload;
      if (contact?.name) {
        contactQuery.value = contact.name;
        selectedContactName.value = contact.name;
      }
    } catch (error) {
      // Ignore error; the user can search for the contact manually
    }
  }
});

const searchContacts = debounce(async query => {
  if (!query || query.length < 2) {
    contactResults.value = [];
    return;
  }
  try {
    const response = await ContactAPI.search(query);
    contactResults.value = response.data.payload || [];
    showContactResults.value = true;
  } catch (error) {
    // Ignore error
  }
}, 300);

watch(contactQuery, value => {
  if (value && value !== selectedContactName.value) {
    form.value.contact_id = null;
    searchContacts(value);
  }
});

const selectContact = contact => {
  form.value.contact_id = contact.id;
  contactQuery.value = contact.name;
  selectedContactName.value = contact.name;
  contactResults.value = [];
  showContactResults.value = false;
};

const buildPayload = () => {
  const payload = {
    name: form.value.name.trim(),
    stage_id: form.value.stage_id,
    priority_level: form.value.priority_level,
    amount_in_cents: Math.round(Number(form.value.amount || 0) * 100),
    contact_id: form.value.contact_id,
    pipeline_id: props.pipelineId,
  };
  if (form.value.conversation_id) {
    payload.conversation_id = Number(form.value.conversation_id);
  }
  if (isEditing.value) {
    payload.status = form.value.status;
    payload.lost_reason = form.value.lost_reason;
  }
  return payload;
};

const save = async () => {
  if (!form.value.name.trim() || !form.value.contact_id) {
    useAlert(t('KANBAN.API.ERROR'));
    return;
  }
  isSaving.value = true;
  try {
    if (isEditing.value) {
      await store.dispatch('kanban/updateDeal', {
        id: props.deal.id,
        ...buildPayload(),
      });
    } else {
      await store.dispatch('kanban/createDeal', buildPayload());
    }
    useAlert(t('KANBAN.API.UPDATE_SUCCESS'));
    emit('saved');
    dialogRef.value?.close?.();
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

const addTask = async () => {
  if (!newTask.value.title.trim()) return;
  try {
    await store.dispatch('kanban/createDealEvent', {
      dealId: props.deal.id,
      kind: 'activity',
      title: newTask.value.title.trim(),
      scheduled_at: newTask.value.scheduled_at || null,
    });
    newTask.value = { title: '', scheduled_at: '' };
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  }
};

const toggleTaskDone = async event => {
  try {
    await store.dispatch('kanban/updateDealEvent', {
      dealId: props.deal.id,
      id: event.id,
      done: !event.done,
    });
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  }
};

const deleteTask = async event => {
  try {
    await store.dispatch('kanban/deleteDealEvent', {
      dealId: props.deal.id,
      id: event.id,
    });
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  }
};
</script>

<template>
  <Dialog
    ref="dialogRef"
    type="edit"
    width="2xl"
    :title="isEditing ? deal.name : t('KANBAN.NEW_DEAL')"
    :confirm-button-label="t('KANBAN.SAVE')"
    :is-loading="isSaving"
    @confirm="save"
    @close="$emit('close')"
  >
    <div class="flex flex-col gap-4">
      <Input
        v-model="form.name"
        :label="t('KANBAN.DEAL_NAME')"
        :placeholder="t('KANBAN.DEAL_NAME_PLACEHOLDER')"
      />
      <div class="relative">
        <Input
          v-model="contactQuery"
          :label="t('KANBAN.CONTACT')"
          :placeholder="t('KANBAN.CONTACT_PLACEHOLDER')"
          @focus="showContactResults = contactResults.length > 0"
        />
        <ul
          v-if="showContactResults && contactResults.length > 0"
          class="absolute z-10 mt-1 max-h-48 w-full overflow-y-auto rounded-lg border border-slate-200 bg-white shadow-lg"
        >
          <li
            v-for="contact in contactResults"
            :key="contact.id"
            class="cursor-pointer px-3 py-2 text-sm hover:bg-slate-100"
            @click="selectContact(contact)"
          >
            {{ contact.name }}
            <span class="text-xs text-slate-500">{{ contact.email }}</span>
          </li>
        </ul>
      </div>
      <div class="grid grid-cols-2 gap-4">
        <label class="flex flex-col gap-1 text-sm font-medium text-slate-700">
          {{ t('KANBAN.STAGES') }}
          <select
            v-model="form.stage_id"
            class="rounded-lg border border-slate-300 px-2 py-2 text-sm"
          >
            <option
              v-for="stage in stages"
              :key="stage.id"
              :value="stage.id"
            >
              {{ stage.name }}
            </option>
          </select>
        </label>
        <label class="flex flex-col gap-1 text-sm font-medium text-slate-700">
          {{ t('KANBAN.PRIORITY') }}
          <select
            v-model="form.priority_level"
            class="rounded-lg border border-slate-300 px-2 py-2 text-sm"
          >
            <option
              v-for="option in priorityOptions"
              :key="option.value"
              :value="option.value"
            >
              {{ option.label }}
            </option>
          </select>
        </label>
      </div>
      <div class="grid grid-cols-2 gap-4">
        <Input
          v-model="form.amount"
          type="number"
          :label="t('KANBAN.AMOUNT')"
          min="0"
        />
        <Input
          v-model="form.conversation_id"
          type="number"
          :label="t('KANBAN.CONVERSATION_ID')"
          :message="t('KANBAN.CONVERSATION_ID_HELP')"
        />
      </div>
      <div v-if="isEditing" class="grid grid-cols-2 gap-4">
        <label class="flex flex-col gap-1 text-sm font-medium text-slate-700">
          {{ t('KANBAN.STATUS') }}
          <select
            v-model="form.status"
            class="rounded-lg border border-slate-300 px-2 py-2 text-sm"
          >
            <option
              v-for="option in statusOptions"
              :key="option.value"
              :value="option.value"
            >
              {{ option.label }}
            </option>
          </select>
        </label>
        <Input
          v-if="form.status === 'lost'"
          v-model="form.lost_reason"
          :label="t('KANBAN.LOST_REASON')"
          :placeholder="t('KANBAN.LOST_REASON_PLACEHOLDER')"
        />
      </div>
      <div v-if="isEditing" class="border-t border-slate-200 pt-4">
        <h3 class="text-sm font-semibold text-slate-800">
          {{ t('KANBAN.HISTORY') }}
        </h3>
        <div class="mt-2 flex gap-2">
          <Input
            v-model="newTask.title"
            class="flex-1"
            :placeholder="t('KANBAN.TASK_TITLE_PLACEHOLDER')"
            @keyup.enter="addTask"
          />
          <input
            v-model="newTask.scheduled_at"
            type="datetime-local"
            class="rounded-lg border border-slate-300 px-2 py-2 text-sm"
          />
          <button
            type="button"
            class="shrink-0 rounded-lg bg-woot-500 px-3 py-2 text-sm font-medium text-white hover:bg-woot-600"
            @click="addTask"
          >
            {{ t('KANBAN.NEW_TASK') }}
          </button>
        </div>
        <ul v-if="events.length > 0" class="mt-3 flex flex-col gap-2">
          <li
            v-for="event in events"
            :key="event.id"
            class="flex items-center justify-between gap-2 rounded-lg bg-slate-50 px-3 py-2 text-sm"
          >
            <span :class="event.done ? 'text-slate-400 line-through' : ''">
              {{ event.title }}
              <span v-if="event.scheduled_at" class="text-xs text-slate-500">
                · {{ new Date(event.scheduled_at).toLocaleString('pt-BR') }}
              </span>
            </span>
            <span class="flex shrink-0 gap-2">
              <button
                v-if="event.kind === 'activity'"
                type="button"
                class="text-xs font-medium text-green-600 hover:underline"
                @click="toggleTaskDone(event)"
              >
                {{ event.done ? t('KANBAN.DONE') : t('KANBAN.MARK_AS_DONE') }}
              </button>
              <button
                v-if="event.kind === 'activity' || event.kind === 'note'"
                type="button"
                class="text-xs font-medium text-red-600 hover:underline"
                @click="deleteTask(event)"
              >
                {{ t('KANBAN.DELETE') }}
              </button>
            </span>
          </li>
        </ul>
        <p v-else class="mt-3 text-sm text-slate-400">
          {{ t('KANBAN.NO_HISTORY') }}
        </p>
      </div>
    </div>
  </Dialog>
</template>
