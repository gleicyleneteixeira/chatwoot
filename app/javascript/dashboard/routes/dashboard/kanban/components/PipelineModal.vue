<script setup>
import { ref, onMounted } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Input from 'dashboard/components-next/input/Input.vue';

const emit = defineEmits(['close', 'saved']);

const { t } = useI18n();
const store = useStore();
const dialogRef = ref(null);
const name = ref('');
const stageNames = ref(
  'New Lead, Qualification, Proposal Sent, Negotiation, Closing'
);
const isSaving = ref(false);

onMounted(() => {
  dialogRef.value?.open?.();
});

const save = async () => {
  const stages = stageNames.value
    .split(',')
    .map(stageName => stageName.trim())
    .filter(Boolean)
    .map((stageName, index) => ({ name: stageName, position: index + 1 }));
  if (!name.value.trim() || stages.length === 0) {
    useAlert(t('KANBAN.API.ERROR'));
    return;
  }
  isSaving.value = true;
  try {
    const pipeline = await store.dispatch('kanban/createPipeline', {
      name: name.value.trim(),
      stages_attributes: stages,
    });
    emit('saved', pipeline);
    dialogRef.value?.close?.();
  } catch (error) {
    const message = error?.message || '';
    useAlert(
      message.includes('has already been taken')
        ? t('KANBAN.API.PIPELINE_NAME_TAKEN')
        : message || t('KANBAN.API.ERROR')
    );
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <Dialog
    ref="dialogRef"
    type="edit"
    :title="t('KANBAN.NEW_PIPELINE')"
    :confirm-button-label="t('KANBAN.CREATE')"
    :is-loading="isSaving"
    @confirm="save"
    @close="$emit('close')"
  >
    <div class="flex flex-col gap-4">
      <Input
        v-model="name"
        :label="t('KANBAN.PIPELINE_NAME')"
        :placeholder="t('KANBAN.PIPELINE_NAME_PLACEHOLDER')"
      />
      <Input
        v-model="stageNames"
        :label="t('KANBAN.STAGE_NAMES')"
        :placeholder="t('KANBAN.STAGE_NAMES_PLACEHOLDER')"
        :message="t('KANBAN.STAGE_NAMES_HELP')"
      />
    </div>
  </Dialog>
</template>
