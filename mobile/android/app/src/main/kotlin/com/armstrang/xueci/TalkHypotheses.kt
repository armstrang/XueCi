package com.armstrang.xueci

import kotlin.math.ln

/** Keeps a bounded set of complete alternatives when an answer has several pieces. */
internal class TalkHypotheses {
    private data class Candidate(val text: String, val cost: Double)

    private var beam = listOf(Candidate("", 0.0))

    fun reset() {
        beam = listOf(Candidate("", 0.0))
    }

    fun add(raw: List<String>) = add(raw, null, "")

    fun add(raw: List<String>, confidences: FloatArray?, separator: String = "") {
        val seen = HashSet<String>()
        val choices = mutableListOf<Pair<String, Double>>()
        for (i in raw.indices) {
            val text = raw[i].trim()
            if (text.isEmpty() || !seen.add(text)) continue
            val stepCost = if (confidences != null && i < confidences.size && confidences[i] > 0f) {
                -ln(confidences[i].coerceIn(0.05f, 1.0f).toDouble()) + i * 0.15
            } else {
                i.toDouble()
            }
            choices.add(text to stepCost)
            if (choices.size >= LIMIT) break
        }
        if (choices.isEmpty()) return
        beam = beam.flatMap { prefix ->
            val join = if (prefix.text.isEmpty() || separator.isEmpty() || prefix.text.last() in PUNCT) "" else separator
            choices.map { (choice, stepCost) ->
                Candidate(prefix.text + join + choice, prefix.cost + stepCost)
            }
        }.sortedBy { it.cost }.distinctBy { it.text }.take(LIMIT)
    }

    fun answers(): List<String> = beam.map { it.text }.filter { it.isNotEmpty() }

    private companion object {
        const val LIMIT = 5
        const val PUNCT = "，。！？；：、,.!?;:"
    }
}
