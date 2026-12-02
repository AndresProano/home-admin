<script setup lang="ts">
import { ref, watch } from 'vue'

/**
 * Campo de dinero que acepta coma o punto como decimal.
 * (Un <input type="number"> en el iPhone en español solo muestra la coma
 *  y el navegador la descarta, así que el valor llega vacío.)
 */
const props = defineProps<{ modelValue: number | null | undefined }>()
const emit = defineEmits<{ 'update:modelValue': [valor: number | null] }>()

/** "256,50" · "256.50" · "1.256,50" · "1,256.50" → número (o null si no se entiende) */
const aNumero = (texto: string): number | null => {
  let t = texto.replace(/[\s$]/g, '')
  if (!t) return null
  const coma = t.lastIndexOf(','), punto = t.lastIndexOf('.')
  if (coma >= 0 && punto >= 0) {
    // el separador que va al final es el decimal; el otro es de miles
    t = coma > punto ? t.replace(/\./g, '').replace(',', '.') : t.replace(/,/g, '')
  } else if (coma >= 0) {
    t = /^\d{1,3}(,\d{3}){2,}$/.test(t) ? t.replace(/,/g, '') : t.replace(',', '.')
  } else if (/^\d{1,3}(\.\d{3}){2,}$/.test(t)) {
    t = t.replace(/\./g, '')
  }
  const n = Number(t)
  return Number.isFinite(n) ? Math.round(n * 100) / 100 : null
}

const aTexto = (n: number | null | undefined) => (n == null || Number.isNaN(n) ? '' : String(n).replace('.', ','))

const texto = ref(aTexto(props.modelValue))

// si el valor cambia desde afuera (botón "Pagar todo", abrir para editar…), mostrarlo
watch(() => props.modelValue, v => {
  if (aNumero(texto.value) !== (v ?? null)) texto.value = aTexto(v)
})

const alEscribir = (e: Event) => {
  // solo dígitos y separadores
  const limpio = (e.target as HTMLInputElement).value.replace(/[^\d.,]/g, '')
  texto.value = limpio
  ;(e.target as HTMLInputElement).value = limpio
  emit('update:modelValue', aNumero(limpio))
}
</script>

<template>
  <input :value="texto" type="text" inputmode="decimal" autocomplete="off" @input="alEscribir" />
</template>
