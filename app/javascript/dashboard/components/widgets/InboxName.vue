<script setup>
import ChannelIcon from 'dashboard/components-next/icon/ChannelIcon.vue';

defineProps({
  inbox: {
    type: Object,
    default: () => {},
  },
});
</script>

<template>
  <div :title="inbox.name" class="flex items-center gap-0.5 min-w-0">
    <!-- Ícone do canal na cor da marca (WhatsApp verde, TikTok, etc.),
      igual ao Kommo: facilita identificar o canal de relance. Canais sem
      variante de marca usam o glifo monocromático, que herda o cinza. -->
    <ChannelIcon
      :inbox="inbox"
      use-brand-icon
      class="size-4 flex-shrink-0 text-n-slate-11"
    />
    <span class="truncate text-label-small text-n-slate-11">
      {{ inbox.name }}
    </span>
  </div>
</template>
