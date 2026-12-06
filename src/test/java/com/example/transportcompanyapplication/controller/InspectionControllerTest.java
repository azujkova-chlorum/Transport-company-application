package com.example.transportcompanyapplication.controller;

import static org.mockito.Mockito.when;

import com.example.transportcompanyapplication.service.api.InspectionService;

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

@ContextConfiguration(classes = {InspectionController.class})
@ExtendWith(SpringExtension.class)
class InspectionControllerTest {
    @Autowired
    private InspectionController inspectionController;

    @MockBean
    private InspectionService inspectionService;

    /**
     * Method under test: {@link InspectionController#getCheckItems()}
     */
    @Test
    void testGetCheckItems() throws Exception {
        when(inspectionService.getCheckItems()).thenReturn(new ArrayList<>());
        MockHttpServletRequestBuilder requestBuilder = MockMvcRequestBuilders.get("/api/inspections/check-items");
        MockMvcBuilders.standaloneSetup(inspectionController)
                .build()
                .perform(requestBuilder)
                .andExpect(MockMvcResultMatchers.status().isOk())
                .andExpect(MockMvcResultMatchers.content().string("[]"));
    }

    /**
     * Method under test: {@link InspectionController#getCars()}
     */
    @Test
    void testGetCars() throws Exception {
        when(inspectionService.getCars()).thenReturn(new ArrayList<>());
        MockHttpServletRequestBuilder requestBuilder = MockMvcRequestBuilders.get("/api/inspections/cars");
        MockMvcBuilders.standaloneSetup(inspectionController)
                .build()
                .perform(requestBuilder)
                .andExpect(MockMvcResultMatchers.status().isOk())
                .andExpect(MockMvcResultMatchers.content().string("[]"));
    }
}
