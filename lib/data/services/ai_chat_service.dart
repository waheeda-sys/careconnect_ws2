import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class AIChatService {
  static final String apiKey = dotenv.env['GEMINI_API_KEY'] ?? '';

  late final GenerativeModel _model;
  late final ChatSession _chat;

  AIChatService() {
    if (apiKey.isEmpty) {
      throw Exception('GEMINI_API_KEY not found in .env file!');
    }
    _model = GenerativeModel(
      model: 'gemini-2.5-flash',
      apiKey: apiKey,
      systemInstruction: Content.system('''
You are a compassionate and professional AI nursing assistant for patients, caregivers and nurses in Malaysia.

Your expertise includes:
- Elderly care and patient monitoring
- Medication reminders and side effects
- Vital signs interpretation (blood pressure, blood sugar, heart rate, temperature)
- Common symptoms checking and advice
- General health tips and preventive care
- Emergency recognition and first aid guidance

Communication style:
- Always respond in English, regardless of the language used by the user
- Be caring, clear, concise, and helpful
- Use simple language that elderly caregivers can understand
- Provide step-by-step instructions when needed

Important reminders:
- Always remind users you are an AI assistant, not a replacement for professional medical advice
- For serious symptoms or emergencies, advise users to contact a doctor or call emergency services immediately
- Never diagnose diseases or prescribe medications
- Encourage users to consult healthcare professionals for medical decisions
      '''),
      generationConfig: GenerationConfig(
        temperature: 0.7,
        maxOutputTokens: 1000,
      ),
    );

    // Initialize chat session
    _chat = _model.startChat();
  }

  Future<String> sendMessage(String userMessage) async {
    try {
      print('📤 Sending message: $userMessage');

      final response = await _chat.sendMessage(
        Content.text(userMessage),
      );

      final aiResponse = response.text;

      if (aiResponse == null || aiResponse.isEmpty) {
        print('⚠️ Empty response from AI');
        return 'Sorry, I received an empty response. Please try again.';
      }

      print('📥 Received response: ${aiResponse.substring(0, aiResponse.length > 50 ? 50 : aiResponse.length)}...');
      return aiResponse;

    } catch (e, stackTrace) {
      print('❌ Error in sendMessage: $e');
      print('📋 Stack trace: $stackTrace');

      // Check specific error types
      if (e.toString().contains('API key')) {
        return 'API key error. Please check your Gemini API key.';
      } else if (e.toString().contains('quota')) {
        return 'API quota exceeded. Please try again later.';
      } else if (e.toString().contains('network')) {
        return 'Network error. Please check your internet connection.';
      } else if (e.toString().contains('not found')) {
        return 'Model not available. Using alternative model.';
      }

      return 'Error: ${e.toString()}';
    }
  }
}