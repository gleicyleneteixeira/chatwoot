<script setup>
import { ref, computed } from 'vue';
import { useVuelidate } from '@vuelidate/core';
import { required } from '@vuelidate/validators';
import { useI18n } from 'vue-i18n';
import { useStore, useStoreGetters } from 'dashboard/composables/store';
import { useAlert } from 'dashboard/composables';
import { copyTextToClipboard } from 'shared/helpers/clipboard';
import router from '../../../../index';
import PageHeader from '../../SettingsSubPageHeader.vue';
import NextButton from 'dashboard/components-next/button/Button.vue';
import AccessToken from 'dashboard/routes/dashboard/settings/profile/AccessToken.vue';

const DEFAULT_WAHA_URL = 'https://waha-lite.bigcreditos.com.br';

const { t } = useI18n();
const store = useStore();
const getters = useStoreGetters();
const uiFlags = getters['inboxes/getUIFlags'];

const channelName = ref('');
const wahaUrl = ref(DEFAULT_WAHA_URL);
const wahaApiKey = ref('');
const createdInbox = ref(null);
const sessionStatus = ref('');
const isCheckingSession = ref(false);
const isRetrying = ref(false);

const rules = {
  channelName: { required },
  wahaUrl: {
    required,
    isHttpUrl: value => value?.startsWith('http'),
  },
};
const v$ = useVuelidate(rules, { channelName, wahaUrl });

const normalizedWahaUrl = computed(() =>
  wahaUrl.value.trim().replace(/\/$/, '')
);

const createdIdentifier = computed(
  () => createdInbox.value?.inbox_identifier || ''
);
const createdSecret = computed(() => createdInbox.value?.secret || '');

// The backend create does not return the WAHA session status in the inbox
// JSON, so the status is read back with the retry endpoint (idempotent:
// it reuses the session when it already exists), like the TikTok Lite
// settings page does with the bridge registration.
const checkSession = async () => {
  isCheckingSession.value = true;
  try {
    const status = await store.dispatch(
      'inboxes/retryWhatsappLiteSession',
      createdInbox.value.id
    );
    sessionStatus.value = status || '';
  } catch (error) {
    useAlert(t('INBOX_MGMT.ADD.WHATSAPP_LITE.RETRY_ERROR'));
  } finally {
    isCheckingSession.value = false;
  }
};

const createChannel = async () => {
  v$.value.$touch();
  if (v$.value.$invalid) {
    return;
  }

  try {
    const additionalAttributes = {
      waha_url: normalizedWahaUrl.value,
    };
    if (wahaApiKey.value.trim()) {
      additionalAttributes.waha_api_key = wahaApiKey.value.trim();
    }
    const inbox = await store.dispatch('inboxes/createChannel', {
      name: channelName.value.trim(),
      channel: {
        type: 'whatsapp_lite',
        additional_attributes: additionalAttributes,
      },
    });
    createdInbox.value = inbox;
    checkSession();
  } catch (error) {
    useAlert(
      error.message || t('INBOX_MGMT.ADD.WHATSAPP_LITE.ERROR_MESSAGE')
    );
  }
};

const copyField = async value => {
  await copyTextToClipboard(value);
  useAlert(t('INBOX_MGMT.ADD.WHATSAPP_LITE.COPIED'));
};

const retrySession = async () => {
  isRetrying.value = true;
  try {
    await checkSession();
  } finally {
    isRetrying.value = false;
  }
};

const goToAddAgents = () => {
  router.replace({
    name: 'settings_inboxes_add_agents',
    params: {
      page: 'new',
      inbox_id: createdInbox.value.id,
    },
  });
};
</script>

<template>
  <div class="h-full w-full p-6 col-span-6">
    <PageHeader
      :header-title="
        createdInbox
          ? $t('INBOX_MGMT.ADD.WHATSAPP_LITE.CREATED_TITLE')
          : $t('INBOX_MGMT.ADD.WHATSAPP_LITE.TITLE')
      "
      :header-content="
        createdInbox
          ? $t('INBOX_MGMT.ADD.WHATSAPP_LITE.CREATED_DESC')
          : $t('INBOX_MGMT.ADD.WHATSAPP_LITE.DESC')
      "
    />
    <form
      v-if="!createdInbox"
      class="flex flex-wrap flex-col mx-0"
      @submit.prevent="createChannel()"
    >
      <div class="flex-shrink-0 flex-grow-0">
        <label :class="{ error: v$.channelName.$error }">
          {{ $t('INBOX_MGMT.ADD.WHATSAPP_LITE.CHANNEL_NAME.LABEL') }}
          <input
            v-model="channelName"
            type="text"
            :placeholder="
              $t('INBOX_MGMT.ADD.WHATSAPP_LITE.CHANNEL_NAME.PLACEHOLDER')
            "
            @blur="v$.channelName.$touch"
          />
          <span v-if="v$.channelName.$error" class="message">{{
            $t('INBOX_MGMT.ADD.WHATSAPP_LITE.CHANNEL_NAME.ERROR')
          }}</span>
        </label>
      </div>

      <div class="flex-shrink-0 flex-grow-0">
        <label :class="{ error: v$.wahaUrl.$error }">
          {{ $t('INBOX_MGMT.ADD.WHATSAPP_LITE.WAHA_URL.LABEL') }}
          <input
            v-model="wahaUrl"
            type="text"
            :placeholder="
              $t('INBOX_MGMT.ADD.WHATSAPP_LITE.WAHA_URL.PLACEHOLDER')
            "
            @blur="v$.wahaUrl.$touch"
          />
          <span v-if="v$.wahaUrl.$error" class="message">{{
            $t('INBOX_MGMT.ADD.WHATSAPP_LITE.WAHA_URL.ERROR')
          }}</span>
        </label>
        <p class="help-text">
          {{ $t('INBOX_MGMT.ADD.WHATSAPP_LITE.WAHA_URL.SUBTITLE') }}
        </p>
      </div>

      <div class="flex-shrink-0 flex-grow-0">
        <label>
          {{ $t('INBOX_MGMT.ADD.WHATSAPP_LITE.API_KEY.LABEL') }}
          <input
            v-model="wahaApiKey"
            type="text"
            :placeholder="
              $t('INBOX_MGMT.ADD.WHATSAPP_LITE.API_KEY.PLACEHOLDER')
            "
          />
        </label>
        <p class="help-text">
          {{ $t('INBOX_MGMT.ADD.WHATSAPP_LITE.API_KEY.SUBTITLE') }}
        </p>
      </div>

      <p class="help-text">
        {{ $t('INBOX_MGMT.ADD.WHATSAPP_LITE.SESSION_NOTE') }}
      </p>

      <div class="w-full mt-4">
        <NextButton
          :is-loading="uiFlags.isCreating"
          type="submit"
          solid
          blue
          :label="$t('INBOX_MGMT.ADD.WHATSAPP_LITE.SUBMIT_BUTTON')"
        />
      </div>
    </form>

    <div v-else class="flex flex-wrap flex-col mx-0 gap-4">
      <p v-if="isCheckingSession" class="text-sm text-n-slate-11">
        {{ $t('INBOX_MGMT.ADD.WHATSAPP_LITE.SETTINGS.CHECKING') }}
      </p>

      <div
        v-if="
          sessionStatus === 'created' || sessionStatus === 'exists'
        "
        class="flex items-center gap-3 px-3 py-2 text-sm border rounded-xl bg-n-teal-3 border-n-teal-4 text-n-teal-11"
      >
        <span>{{
          sessionStatus === 'created'
            ? $t('INBOX_MGMT.ADD.WHATSAPP_LITE.SESSION_CREATED')
            : $t('INBOX_MGMT.ADD.WHATSAPP_LITE.SESSION_EXISTS')
        }}</span>
      </div>

      <div
        v-if="sessionStatus === 'failed'"
        class="flex items-center justify-between gap-3 px-3 py-2 text-sm border rounded-xl bg-n-amber-3 border-n-amber-4 text-n-amber-11"
      >
        <span>{{
          $t('INBOX_MGMT.ADD.WHATSAPP_LITE.SESSION_FAILED')
        }}</span>
        <NextButton
          slate
          outline
          type="button"
          :is-loading="isRetrying"
          :label="$t('INBOX_MGMT.ADD.WHATSAPP_LITE.RETRY_BUTTON')"
          @click="retrySession()"
        />
      </div>

      <div
        v-if="sessionStatus === 'skipped'"
        class="flex items-center gap-3 px-3 py-2 text-sm border rounded-xl bg-n-amber-3 border-n-amber-4 text-n-amber-11"
      >
        <span>{{
          $t('INBOX_MGMT.ADD.WHATSAPP_LITE.SESSION_SKIPPED')
        }}</span>
      </div>

      <div class="flex-shrink-0 flex-grow-0">
        <label>
          {{ $t('INBOX_MGMT.ADD.WHATSAPP_LITE.IDENTIFIER_LABEL') }}
          <div class="flex flex-row gap-2">
            <woot-input
              :model-value="createdIdentifier"
              class="flex-1 [&>input]:!mb-0"
              readonly
            />
            <NextButton
              slate
              outline
              type="button"
              icon="i-lucide-copy"
              :label="$t('PROFILE_SETTINGS.FORM.ACCESS_TOKEN.COPY')"
              @click="copyField(createdIdentifier)"
            />
          </div>
        </label>
      </div>

      <div class="flex-shrink-0 flex-grow-0">
        <label>
          {{ $t('INBOX_MGMT.ADD.WHATSAPP_LITE.SECRET_LABEL') }}
          <AccessToken
            :value="createdSecret"
            :show-reset-button="false"
            @on-copy="copyField"
          />
        </label>
      </div>

      <div class="w-full mt-4">
        <NextButton
          solid
          blue
          :label="$t('INBOX_MGMT.ADD.WHATSAPP_LITE.CONTINUE_BUTTON')"
          @click="goToAddAgents()"
        />
      </div>
    </div>
  </div>
</template>
