package com.benwo.benwo

// 由 tool/scene/gen.py 生成，改 tool/scene/scenes.py
// v：主体位置 2、变暗 4、A 4、B 4、C 4、R0 4、R1 4
class SceneDef(val fx: String, val im: String, val im2: String, val map: String, val v: FloatArray)

object SceneTable {
    val all = mapOf(
        "now" to SceneDef("air", "now_night", "", "now", floatArrayOf(0.72f, 0.45f, 0.52f, 0.86f, 1.0f, 1.0f, 0.03f, 0.002f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 1.0f, 0.0f, 1.0f, 1.0f, 0.0f, 0.0f, -1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f)),
        "tired" to SceneDef("rain", "tired", "tired_blur", "tired", floatArrayOf(0.5f, 0.5f, 0.6f, 0.95f, 1.0f, 1.0f, 1.0f, 0.72f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f)),
        "bored" to SceneDef("air", "bored", "", "bored", floatArrayOf(0.58f, 0.5f, 0.56f, 0.9f, 1.0f, 1.0f, 0.04f, 0.002f, 0.0f, 0.0f, 0.0f, 0.0f, 0.6f, 0.0f, 0.0f, 0.1f, 1.0f, 0.0f, 0.789f, 0.243f, 0.085f, 0.0045f, 0.667f, 0.64f, 0.105f, 0.0032f)),
        "avoid" to SceneDef("lamp", "avoid", "", "avoid", floatArrayOf(0.55f, 0.5f, 0.66f, 0.96f, 1.0f, 1.0f, 0.06f, 0.42f, 0.42f, 0.0f, 0.605f, 0.322f, -0.1f, 1.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f)),
        "water" to SceneDef("water", "water", "", "water", floatArrayOf(0.5f, 0.47f, 0.62f, 0.98f, 1.0f, 1.0f, 0.06f, 0.0f, 0.0f, 0.0f, 0.5005f, 0.4686f, 1.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f)),
        "mine" to SceneDef("air", "mine", "", "mine", floatArrayOf(0.5f, 0.4f, 0.5f, 0.84f, 1.0f, 1.0f, 0.03f, 0.001f, 0.0f, 0.085f, 0.5109f, 0.1996f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f)),
        "guard" to SceneDef("air", "guard", "", "guard", floatArrayOf(0.5f, 0.45f, 0.56f, 0.9f, 1.0f, 1.0f, 0.0f, 0.0f, 0.55f, 0.0f, 0.0f, 0.0f, 0.66f, 0.0f, 0.0f, 0.16f, 1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f)),
        "focus" to SceneDef("sea", "focus", "", "focus", floatArrayOf(0.5f, 0.45f, 0.62f, 0.94f, 1.0f, 1.0f, 0.745f, 0.0f, 0.0f, 0.0f, 0.4994f, 0.2865f, 0.35f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f)),
        "plan" to SceneDef("air", "plan", "", "plan", floatArrayOf(0.5f, 0.45f, 0.58f, 0.92f, 1.0f, 1.0f, 0.01f, -0.002f, 0.0f, 0.0f, 0.0f, 0.0f, 0.45f, 0.0f, 0.0f, 0.22f, 1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f)),
        "report" to SceneDef("air", "report", "", "report", floatArrayOf(0.5f, 0.45f, 0.55f, 0.92f, 1.0f, 1.0f, 0.01f, -0.016f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f)),
        "blank" to SceneDef("air", "blank", "", "blank", floatArrayOf(0.55f, 0.45f, 0.56f, 0.9f, 1.0f, 1.0f, 0.012f, 0.003f, 0.0f, 0.0f, 0.0f, 0.0f, 0.56f, 0.0f, 0.0f, 0.34f, 1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f)),
        "urge" to SceneDef("sea", "urge", "", "urge", floatArrayOf(0.45f, 0.4f, 0.62f, 0.95f, 1.0f, 1.0f, 0.05f, 0.0f, 1.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f)),
        "meet" to SceneDef("air", "meet", "", "meet", floatArrayOf(0.5f, 0.45f, 0.58f, 0.92f, 1.0f, 1.0f, 0.03f, 0.001f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f)),
        "habit" to SceneDef("air", "habit", "", "habit", floatArrayOf(0.55f, 0.45f, 0.6f, 0.94f, 1.0f, 1.0f, 0.0f, 0.0f, 0.95f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f)),
        "brain" to SceneDef("air", "brain", "", "brain", floatArrayOf(0.6f, 0.5f, 0.6f, 0.94f, 1.0f, 1.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.7f, 0.0f, 1.0f, 0.1f, 1.0f, 1.0f, 0.0f, 0.0f, -1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f)),
        "goal" to SceneDef("air", "goal", "", "goal", floatArrayOf(0.5f, 0.42f, 0.6f, 0.94f, 1.0f, 1.0f, 0.045f, 0.004f, 0.35f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f)),
        "library" to SceneDef("lamp", "library", "", "library", floatArrayOf(0.6f, 0.45f, 0.6f, 0.94f, 1.0f, 1.0f, 0.1f, 0.55f, 0.75f, 0.0f, 0.732f, 0.185f, -0.12f, 1.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f, 0.0f, 0.0f, -1.0f, 0.0f)),
    )
}
