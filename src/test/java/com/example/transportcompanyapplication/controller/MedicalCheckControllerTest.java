package com.example.transportcompanyapplication.controller;

import static org.mockito.Mockito.when;

import com.example.transportcompanyapplication.service.api.MedicalCheckService;

import java.util.ArrayList;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.test.context.ContextConfiguration;
import org.springframework.test.context.junit.jupiter.SpringExtension;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.MockMvcRequestBuilders;
import org.springframework.test.web.servlet.result.MockMvcResultMatchers;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

@ContextConfiguration(classes = {MedicalCheckController.class})
@ExtendWith(SpringExtension.class)
class MedicalCheckControllerTest {
    @Autowired
    private MedicalCheckController medicalCheckController;

    @MockBean
    private MedicalCheckService medicalCheckService;

    /**
     * Method under test: {@link MedicalCheckController#getDriversStatus()}
     */
    @Test
    void testGetDriversStatus() throws Exception {
        when(medicalCheckService.getDriversStatus()).thenReturn(new ArrayList<>());
        MockHttpServletRequestBuilder requestBuilder = MockMvcRequestBuilders.get("/api/medical-checks");
        MockMvcBuilders.standaloneSetup(medicalCheckController)
                .build()
                .perform(requestBuilder)
                .andExpect(MockMvcResultMatchers.status().isOk())
                .andExpect(MockMvcResultMatchers.content().string("[]"));
    }
}
