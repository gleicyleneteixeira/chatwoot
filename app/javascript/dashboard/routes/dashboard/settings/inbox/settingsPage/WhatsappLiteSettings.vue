<script setup>
import { ref, onMounted } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore } from 'dashboard/composables/store';
import { useAlert } from 'dashboard/composables';
import NextButton from 'dashboard/components-next/button/Button.vue';
import WhatsappLiteLogin from '../channels/WhatsappLiteLogin.vue';

const props = defineProps({
  inbox: {
    type: Object,
    required: true,
  },
});

const { t } = useI18n();
const store = useStore();

const showLogin = ref(false);
const sessionStatus = ref('');
const isCheckingSession = ref(false);

// The WAHA session is not stored on the Chatwoot side: the only way to
// know its state is to (re)create it. The action is idempotent (it reuses
// the session when it already exists) and is the same as the "Try
// connecting again" button on the creation screen.
const checkSession = async () => {
  isCheckingSession.value = true;
  try {
    const status = await store.dispatch(
      'inboxes/retryWhatsappLiteSession',
      props.inbox.id
    );
    sessionStatus.value = status || '';
  } catch (error) {
    useAlert(t('INBOX_MGMT.ADD.WHATSAPP_LITE.RETRY_ERROR'));
  } finally {
    isCheckingSession.value = false;
  }
};

onMounted(checkSession);
</script>

<template>
  <div class="flex flex-col gap-4">
    <h3 class="text-sm font-medium text-n-slate-12">
      {{ $t('INBOX_MGMT.TABS.WHATSAPP_LITE_LOGIN') }}
    </h3>
    <p class="text-sm text-n-slate-11">
      {{ $t('INBOX_MGMT.ADD.WHATSAPP_LITE.SETTINGS.DESC') }}
    </p>

    <p v-if="isCheckingSession" class="text-sm text-n-slate-11">
      {{ $t('INBOX_MGMT.ADD.WHATSAPP_LITE.SETTINGS.CHECKING') }}
    </p>

    <div
      v-if="sessionStatus === 'created' || sessionStatus === 'exists'"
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
        :is-loading="isCheckingSession"
        :label="$t('INBOX_MGMT.ADD.WHATSAPP_LITE.RETRY_BUTTON')"
        @click="checkSession()"
      />
    </div>

    <div
      v-if="sessionStatus === 'skipped'"
      class="flex items-center gap-3 px-3 py-2 text-sm border rounded-xl bg-n-amber-3 border-n-amber-4 text-n-amber-11"
    >
      <span>{{
        $t('INBOX_MGMT.ADD.WHATSAPP_LITE.SETTINGS.NO_KEY')
      }}</span>
    </div>

    <div>
      <NextButton
        solid
        blue
        type="button"
        :label="
          $t(
            showLogin
              ? 'INBOX_MGMT.ADD.WHATSAPP_LITE.SETTINGS.CLOSE_BUTTON'
              : 'INBOX_MGMT.ADD.WHATSAPP_LITE.SETTINGS.OPEN_QR_BUTTON'
          )
        "
        @click="showLogin = !showLogin"
      />
    </div>

    <WhatsappLiteLogin v-if="showLogin" :inbox-id="inbox.id" />
  </div>
</template>
