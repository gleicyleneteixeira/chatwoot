<script setup>
import { ref, onMounted, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore } from 'vuex';
import { debounce } from '@chatwoot/utils';
import { useAlert } from 'dashboard/composables';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import ContactAPI from 'dashboard/api/contacts';
import DealCustomFieldInputs from './DealCustomFieldInputs.vue';

// Este modal só cria negócio novo. Editar um negócio existente é papel da
// gaveta lateral (DealDrawer), aberta ao clicar no card no Kanban.
const props = defineProps({
  stages: {
    type: Array,
    default: () => [],
  },
  pipelineId: {
    type: [Number, String],
    default: null,
  },
  customFieldDefinitions: {
    type: Array,
    default: () => [],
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

const form = ref({
  name: '',
  stage_id: props.stages[0]?.id || null,
  priority_level: 'none',
  amount: '',
  expected_close_at: '',
  contact_id: props.prefilledContactId || null,
  custom_attributes: {},
  // O campo mostra o número da conversa que aparece na tela (display_id),
  // não o id interno — o servidor traduz antes de salvar.
  conversation_id: props.prefilledConversationId || '',
});
const contactQuery = ref('');
const selectedContactName = ref('');
const contactResults = ref([]);
const showContactResults = ref(false);
const isSaving = ref(false);

const priorityOptions = [
  { value: 'none', label: t('KANBAN.PRIORITY_NONE') },
  { value: 'low', label: t('KANBAN.PRIORITY_LOW') },
  { value: 'medium', label: t('KANBAN.PRIORITY_MEDIUM') },
  { value: 'high', label: t('KANBAN.PRIORITY_HIGH') },
];

onMounted(async () => {
  dialogRef.value?.open?.();
  if (props.prefilledContactId && !contactQuery.value) {
    try {
      const response = await ContactAPI.show(props.prefilledContactId);
      const contact = response.data.payload;
      if (contact?.name) {
        contactQuery.value = contact.name;
        selectedContactName.value = contact.name;
        fillNameFromContact(contact.name);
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

// O nome do negócio já vem com o nome do contato para ganhar tempo; o
// usuário pode apagar ou editar. Só preenche quando o campo está vazio
// ou ainda tem o nome do contato anterior (ou seja, não foi editado).
const fillNameFromContact = contactName => {
  const currentName = form.value.name.trim();
  if (!currentName || currentName === selectedContactName.value) {
    form.value.name = contactName;
  }
};

const selectContact = contact => {
  fillNameFromContact(contact.name);
  form.value.contact_id = contact.id;
  contactQuery.value = contact.name;
  selectedContactName.value = contact.name;
  contactResults.value = [];
  showContactResults.value = false;
};

const onCustomFieldChange = ({ id, value }) => {
  form.value.custom_attributes[id] = value;
};

const buildPayload = () => {
  const payload = {
    name: form.value.name.trim(),
    stage_id: form.value.stage_id,
    priority_level: form.value.priority_level,
    amount_in_cents: Math.round(Number(form.value.amount || 0) * 100),
    expected_close_at: form.value.expected_close_at || null,
    contact_id: form.value.contact_id,
    pipeline_id: props.pipelineId,
  };
  // Só envia os valores dos campos que ainda existem no funil; campo
  // limpo some do negócio (a chave não vai no payload).
  const customAttributes = {};
  props.customFieldDefinitions.forEach(definition => {
    const value = form.value.custom_attributes[definition.id];
    if (value !== '' && value !== null && value !== undefined) {
      customAttributes[definition.id] = value;
    }
  });
  payload.custom_attributes = customAttributes;
  if (form.value.conversation_id) {
    payload.conversation_id = Number(form.value.conversation_id);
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
    await store.dispatch('kanban/createDeal', buildPayload());
    useAlert(t('KANBAN.API.CREATE_SUCCESS'));
    emit('saved');
    dialogRef.value?.close?.();
  } catch (error) {
    useAlert(t('KANBAN.API.ERROR'));
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <Dialog
    ref="dialogRef"
    type="edit"
    width="2xl"
    :overflow-y-auto="true"
    :title="t('KANBAN.NEW_DEAL')"
    :confirm-button-label="t('KANBAN.SAVE')"
    :is-loading="isSaving"
    @confirm="save"
    @close="$emit('close')"
  >
    <div class="flex flex-col gap-4 max-h-[70dvh] overflow-y-auto pr-1">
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
          class="absolute z-10 mt-1 max-h-48 w-full overflow-y-auto rounded-lg border border-slate-200 bg-white shadow-lg dark:border-slate-700 dark:bg-slate-800"
        >
          <li
            v-for="contact in contactResults"
            :key="contact.id"
            class="cursor-pointer px-3 py-2 text-sm hover:bg-slate-100 dark:hover:bg-slate-700"
            @click="selectContact(contact)"
          >
            {{ contact.name }}
            <span class="text-xs text-slate-500 dark:text-slate-400">{{ contact.email }}</span>
          </li>
        </ul>
      </div>
      <div class="grid grid-cols-2 gap-4">
        <label class="flex flex-col gap-1 text-sm font-medium text-slate-700 dark:text-slate-200">
          {{ t('KANBAN.STAGES') }}
          <select
            v-model="form.stage_id"
            class="rounded-lg border border-slate-300 px-2 py-2 text-sm bg-white dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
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
        <label class="flex flex-col gap-1 text-sm font-medium text-slate-700 dark:text-slate-200">
          {{ t('KANBAN.PRIORITY') }}
          <select
            v-model="form.priority_level"
            class="rounded-lg border border-slate-300 px-2 py-2 text-sm bg-white dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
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
      <label class="flex flex-col gap-1 text-sm font-medium text-slate-700 dark:text-slate-200">
        {{ t('KANBAN.EXPECTED_CLOSE_AT') }}
        <input
          v-model="form.expected_close_at"
          type="date"
          class="rounded-lg border border-slate-300 px-2 py-2 text-sm bg-white dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
        />
      </label>
      <div
        v-if="customFieldDefinitions.length > 0"
        class="flex flex-col gap-4 border-t border-slate-200 pt-4 dark:border-slate-700"
      >
        <h3 class="text-sm font-semibold text-slate-800 dark:text-slate-100">
          {{ t('KANBAN.CUSTOM_FIELDS') }}
        </h3>
        <DealCustomFieldInputs
          :definitions="customFieldDefinitions"
          :values="form.custom_attributes"
          @change="onCustomFieldChange"
        />
      </div>
    </div>
  </Dialog>
</template>
