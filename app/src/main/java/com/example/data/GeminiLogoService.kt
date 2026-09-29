package com.example.data

import com.example.BuildConfig
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.TimeUnit

data class AiBrandConcept(
    val brandName: String,
    val slogans: List<String>,
    val primaryColorHex: String,
    val secondaryColorHex: String,
    val bgPrimaryHex: String,
    val recommendedIconKey: String,
    val recommendedBadgeShape: String,
    val recommendedFontStyle: String,
    val brandStory: String,
    val colorPsychology: String
)

class GeminiLogoService {

    private val client = OkHttpClient.Builder()
        .connectTimeout(30, TimeUnit.SECONDS)
        .readTimeout(30, TimeUnit.SECONDS)
        .writeTimeout(30, TimeUnit.SECONDS)
        .build()

    suspend fun generateBrandConcept(
        companyName: String,
        industry: String,
        styleVibe: String,
        description: String
    ): Result<AiBrandConcept> = withContext(Dispatchers.IO) {
        val apiKey = try {
            BuildConfig.GEMINI_API_KEY
        } catch (e: Exception) {
            ""
        }

        if (apiKey.isBlank() || apiKey == "MY_GEMINI_API_KEY") {
            // Return intelligent contextual fallback if key is not yet set
            return@withContext Result.success(getSmartOfflineConcept(companyName, industry, styleVibe))
        }

        try {
            val prompt = """
                You are a world-class commercial brand designer and logo identity consultant.
                Create a complete visual brand identity and logo concept for this business:
                - Company Name: $companyName
                - Industry: $industry
                - Preferred Aesthetic / Style: $styleVibe
                - Notes / Details: $description

                Available icon keys:
                "crown", "diamond", "shield_crest", "laurel_wreath", "rocket", "microchip", "infinity_loop", "lightning_power", "coffee_cup", "chef_hat", "wheat_stalk", "modern_skyline", "architect_roof", "lotus_flower", "leaf_nature", "growth_bars", "globe_network", "art_palette", "camera_aperture"

                Available badge shapes: "NONE", "CIRCLE", "HEXAGON", "SHIELD", "ROUNDED_SQUARE", "DIAMOND", "ELEGANT_RING"
                Available font styles: "MODERN_SANS", "LUXURY_SERIF", "BOLD_TECH", "GEOMETRIC", "CALLIGRAPHY_ARABIC", "ELEGANT_SCRIPT"

                Respond strictly with valid JSON only (no markdown, no backticks, no wrap):
                {
                   "slogans": ["سلوجان أول جذاب", "سلوجان ثاني أنيق", "English or secondary tagline"],
                   "primaryColorHex": "#HEX",
                   "secondaryColorHex": "#HEX",
                   "bgPrimaryHex": "#HEX",
                   "recommendedIconKey": "one of the available keys",
                   "recommendedBadgeShape": "one of the badge shapes",
                   "recommendedFontStyle": "one of the font styles",
                   "brandStory": "نبذة تسويقية ملهمة عن الهوية باللغة العربية",
                   "colorPsychology": "دلالة ومعنى الألوان المختارة تجارياً"
                }
            """.trimIndent()

            val jsonBody = JSONObject().apply {
                val contents = JSONArray().apply {
                    put(JSONObject().apply {
                        put("parts", JSONArray().apply {
                            put(JSONObject().apply {
                                put("text", prompt)
                            })
                        })
                    })
                }
                put("contents", contents)
                put("generationConfig", JSONObject().apply {
                    put("temperature", 0.7)
                    put("responseMimeType", "application/json")
                })
            }

            val request = Request.Builder()
                .url("https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash:generateContent?key=$apiKey")
                .post(jsonBody.toString().toRequestBody("application/json".toMediaType()))
                .build()

            val response = client.newCall(request).execute()
            if (!response.isSuccessful) {
                return@withContext Result.success(getSmartOfflineConcept(companyName, industry, styleVibe))
            }

            val responseBody = response.body?.string() ?: ""
            val root = JSONObject(responseBody)
            val candidates = root.getJSONArray("candidates")
            val candidate = candidates.getJSONObject(0)
            val textContent = candidate.getJSONObject("content").getJSONArray("parts").getJSONObject(0).getString("text")

            val parsedJson = JSONObject(textContent.trim().removePrefix("```json").removePrefix("```").removeSuffix("```").trim())

            val slogansList = mutableListOf<String>()
            val slogansArray = parsedJson.optJSONArray("slogans")
            if (slogansArray != null) {
                for (i in 0 until slogansArray.length()) {
                    slogansList.add(slogansArray.getString(i))
                }
            }
            if (slogansList.isEmpty()) {
                slogansList.add("التميز في أدق التفاصيل")
            }

            val concept = AiBrandConcept(
                brandName = companyName.ifBlank { "علامتي التجارية" },
                slogans = slogansList,
                primaryColorHex = parsedJson.optString("primaryColorHex", "#F59E0B"),
                secondaryColorHex = parsedJson.optString("secondaryColorHex", "#FCD34D"),
                bgPrimaryHex = parsedJson.optString("bgPrimaryHex", "#0F172A"),
                recommendedIconKey = parsedJson.optString("recommendedIconKey", "crown"),
                recommendedBadgeShape = parsedJson.optString("recommendedBadgeShape", "ELEGANT_RING"),
                recommendedFontStyle = parsedJson.optString("recommendedFontStyle", "LUXURY_SERIF"),
                brandStory = parsedJson.optString("brandStory", "هوية تعبر عن الرقي والابتكار"),
                colorPsychology = parsedJson.optString("colorPsychology", "تناغم لوني يعزز ثقة العملاء وفخامة العلامة")
            )

            Result.success(concept)
        } catch (e: Exception) {
            Result.success(getSmartOfflineConcept(companyName, industry, styleVibe))
        }
    }

    private fun getSmartOfflineConcept(companyName: String, industry: String, styleVibe: String): AiBrandConcept {
        val name = companyName.ifBlank { "شعار المستقبل" }
        return when {
            industry.contains("تقنية") || industry.contains("برمجة") || styleVibe.contains("Tech") -> {
                AiBrandConcept(
                    brandName = name,
                    slogans = listOf("الجيل القادم من الابتكار الذكي", "Empowering Digital Futures", "حلول تقنية بلا حدود"),
                    primaryColorHex = "#06B6D4",
                    secondaryColorHex = "#3B82F6",
                    bgPrimaryHex = "#090E17",
                    recommendedIconKey = "microchip",
                    recommendedBadgeShape = "HEXAGON",
                    recommendedFontStyle = "BOLD_TECH",
                    brandStory = "هوية رقمية حديثة تبرز السرعة والذكاء الاصطناعي وبناء أنظمة المستقبل المتطورة.",
                    colorPsychology = "السيان والأزرق يعكسان التكنولوجيا الفائقة، الأمان المعلوماتي، والثقة البرمجية."
                )
            }
            industry.contains("مطاعم") || industry.contains("قهوة") || industry.contains("مقهى") -> {
                AiBrandConcept(
                    brandName = name,
                    slogans = listOf("مذاق الأصالة وجودة التحميص", "Where Flavor Meets Passion", "نكهات تصنع الذكريات"),
                    primaryColorHex = "#F59E0B",
                    secondaryColorHex = "#D97706",
                    bgPrimaryHex = "#23150D",
                    recommendedIconKey = "coffee_cup",
                    recommendedBadgeShape = "CIRCLE",
                    recommendedFontStyle = "CALLIGRAPHY_ARABIC",
                    brandStory = "هوية دافئة تحتفي بأصول الضيافة العربية وفن تحضير المشروبات والأطعمة الفاخرة.",
                    colorPsychology = "درجات الكراميل والبني الدافئ تحفز حاسة التذوق والشعور بالراحة والحميمية."
                )
            }
            industry.contains("عقارات") || industry.contains("بناء") || industry.contains("هندسة") -> {
                AiBrandConcept(
                    brandName = name,
                    slogans = listOf("نبني آفاق المستقبل بإتقان", "Building Tomorrow's Skylines", "استثمار راسخ ورفاهية مستدامة"),
                    primaryColorHex = "#38BDF8",
                    secondaryColorHex = "#0284C7",
                    bgPrimaryHex = "#082F49",
                    recommendedIconKey = "architect_roof",
                    recommendedBadgeShape = "ROUNDED_SQUARE",
                    recommendedFontStyle = "GEOMETRIC",
                    brandStory = "هوية معمارية راسخة تؤكد على الاستقرار، المتانة الهندسية، وفخامة المشاريع العقارية.",
                    colorPsychology = "الأزرق المعماري يرمز للرسوخ، الصلابة، والأفق المفتوح للاستثمار الآمن."
                )
            }
            industry.contains("صحة") || industry.contains("جمال") || industry.contains("عناية") -> {
                AiBrandConcept(
                    brandName = name,
                    slogans = listOf("نقاء الطبيعة وتوازن الحياة", "Pure Natural Harmony", "إشراقة تدوم ورعاية متكاملة"),
                    primaryColorHex = "#34D399",
                    secondaryColorHex = "#10B981",
                    bgPrimaryHex = "#064E3B",
                    recommendedIconKey = "lotus_flower",
                    recommendedBadgeShape = "CIRCLE",
                    recommendedFontStyle = "MODERN_SANS",
                    brandStory = "هوية حيوية تبعث على الاسترخاء والتوازن العضوي وتجديد طاقة الجسد والروح.",
                    colorPsychology = "الأخضر الزمردي يعبر عن النمو، النقاء، العافية، والطبيعة الخالصة."
                )
            }
            else -> { // Luxury & Commercial default
                AiBrandConcept(
                    brandName = name,
                    slogans = listOf("فخامة تليق بطموحك", "Elegance Redefined", "ريادة وثقة تصنع الفارق"),
                    primaryColorHex = "#F59E0B",
                    secondaryColorHex = "#FCD34D",
                    bgPrimaryHex = "#0F172A",
                    recommendedIconKey = "crown",
                    recommendedBadgeShape = "ELEGANT_RING",
                    recommendedFontStyle = "LUXURY_SERIF",
                    brandStory = "هوية ملكية راقية مصممة لترسيخ الهيبة التجارية والتميز التنافسي في السوق.",
                    colorPsychology = "الذهب الملكي يجسد القيمة العالية، الازدهار، والتميز الاستثنائي."
                )
            }
        }
    }
}
