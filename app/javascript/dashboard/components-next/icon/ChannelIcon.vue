<script setup>
import { computed, toRef } from 'vue';
import { useChannelIcon, useChannelBrandIcon } from './provider';
import Icon from 'next/icon/Icon.vue';

const props = defineProps({
  inbox: {
    type: Object,
    required: true,
  },
  useBrandIcon: {
    type: Boolean,
    default: false,
  },
});

defineOptions({ inheritAttrs: false });

const inboxRef = toRef(props, 'inbox');
const channelIcon = useChannelIcon(inboxRef);
const brandIcon = useChannelBrandIcon(inboxRef);

const icon = computed(() =>
  props.useBrandIcon && brandIcon.value ? brandIcon.value : channelIcon.value
);

// Só o TikTok ganha fundinho claro no tema escuro: a nota preta do
// ícone da marca some no fundo escuro. Os outros ícones de marca
// (WhatsApp verde, Instagram, etc.) ficam como estão, sem chip.
const isTiktokBrandIcon = computed(
  () => props.useBrandIcon && brandIcon.value === 'i-logos-tiktok-icon'
);
</script>

<template>
  <span
    class="relative inline-flex"
    :class="
      isTiktokBrandIcon ? 'dark:rounded-full dark:bg-white dark:p-[2px]' : ''
    "
    v-bind="$attrs"
  >
    <Icon :icon="icon" class="size-full" />
  </span>
</template>
