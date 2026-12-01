<script setup>
import Input from 'dashboard/components-next/input/Input.vue';

const props = defineProps({
  definitions: {
    type: Array,
    default: () => [],
  },
  values: {
    type: Object,
    default: () => ({}),
  },
});

const emit = defineEmits(['change']);

const onChange = (definition, value) => {
  emit('change', { id: definition.id, value });
};
</script>

<template>
  <div
    v-for="definition in definitions"
    :key="definition.id"
  >
    <Input
      v-if="
        definition.field_type === 'text' ||
        definition.field_type === 'number' ||
        definition.field_type === 'currency'
      "
      :model-value="values[definition.id]"
      :type="definition.field_type === 'text' ? 'text' : 'number'"
      :label="definition.name"
      :min="definition.field_type === 'text' ? undefined : '0'"
      @update:model-value="onChange(definition, $event)"
    />
    <label
      v-else-if="definition.field_type === 'date'"
      class="flex flex-col gap-1 text-sm font-medium text-slate-700 dark:text-slate-200"
    >
      {{ definition.name }}
      <input
        :value="values[definition.id]"
        type="date"
        class="rounded-lg border border-slate-300 px-2 py-2 text-sm bg-white dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
        @change="onChange(definition, $event.target.value)"
      />
    </label>
    <label
      v-else-if="definition.field_type === 'select'"
      class="flex flex-col gap-1 text-sm font-medium text-slate-700 dark:text-slate-200"
    >
      {{ definition.name }}
      <select
        :value="values[definition.id]"
        class="rounded-lg border border-slate-300 px-2 py-2 text-sm bg-white dark:border-slate-600 dark:bg-slate-800 dark:text-slate-100"
        @change="onChange(definition, $event.target.value)"
      >
        <option value="" />
        <option
          v-for="option in definition.options || []"
          :key="option"
          :value="option"
        >
          {{ option }}
        </option>
      </select>
    </label>
  </div>
</template>
