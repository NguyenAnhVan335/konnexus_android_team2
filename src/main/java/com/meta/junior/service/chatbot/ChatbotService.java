package com.meta.junior.service.chatbot;

import com.meta.junior.common.BotConfigDefaults;
import com.meta.junior.service.admin.SystemConfigService;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.context.control.ActivateRequestContext;
import jakarta.inject.Inject;

/**
 * Ghép prompt hệ thống động (admin cấu hình) với nội dung người dùng rồi gọi AI.
 */
@ApplicationScoped
public class ChatbotService {

    /** Nhãn phân tách để model phân biệt chỉ dẫn hệ thống với nội dung người dùng. */
    private static final String SYSTEM_LABEL = "HƯỚNG DẪN HỆ THỐNG:";
    private static final String USER_LABEL = "NỘI DUNG NGƯỜI DÙNG:";

    @Inject
    AIService aiService;

    @Inject
    SystemConfigService systemConfigService;

    @ActivateRequestContext
    public String ask(String prompt) {
        return aiService.chat(buildChatPrompt(systemConfigService.getBotSystemPrompt(), prompt));
    }

    @ActivateRequestContext
    public String summerize(String prompt) {
        return aiService.summarize(buildSummaryPrompt(systemConfigService.getBotSystemPrompt(), prompt));
    }

    /** Prompt gửi AI cho câu hỏi thường: prompt admin + câu hỏi. */
    public static String buildChatPrompt(String systemPrompt, String userMessage) {
        String instructions = normalizeSystemPrompt(systemPrompt);
        return SYSTEM_LABEL + "\n" + instructions + "\n\n"
                + USER_LABEL + "\n" + (userMessage == null ? "" : userMessage.trim());
    }

    /** Prompt gửi AI cho tóm tắt: prompt admin + yêu cầu tóm tắt + lịch sử chat. */
    public static String buildSummaryPrompt(String systemPrompt, String chatHistory) {
        String instructions = normalizeSystemPrompt(systemPrompt);
        return SYSTEM_LABEL + "\n" + instructions + "\n\n"
                + BotConfigDefaults.SUMMARY_INSTRUCTION + "\n\n"
                + USER_LABEL + "\n" + (chatHistory == null ? "" : chatHistory.trim());
    }

    private static String normalizeSystemPrompt(String systemPrompt) {
        return systemPrompt == null || systemPrompt.isBlank()
                ? BotConfigDefaults.DEFAULT_SYSTEM_PROMPT
                : systemPrompt.trim();
    }
}
