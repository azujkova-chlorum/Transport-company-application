package com.example.transportcompanyapplication.controller;

import static org.mockito.Mockito.when;

import com.example.transportcompanyapplication.service.api.ReleaseService;

import java.util.ArrayList;
import java.util.Collections;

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

@ContextConfiguration(classes = {ReleaseController.class})
@ExtendWith(SpringExtension.class)
class ReleaseControllerTest {
    @Autowired
    private ReleaseController releaseController;

    @MockBean
    private ReleaseService releaseService;

    /**
     * Method under test: {@link ReleaseController#getBoard()}
     */
    @Test
    void testGetBoard() throws Exception {
        when(releaseService.getBoard()).thenReturn(new ArrayList<>());
        MockHttpServletRequestBuilder requestBuilder = MockMvcRequestBuilders.get("/api/release/board");
        MockMvcBuilders.standaloneSetup(releaseController)
                .build()
                .perform(requestBuilder)
                .andExpect(MockMvcResultMatchers.status().isOk())
                .andExpect(MockMvcResultMatchers.content().contentType("application/json"))
                .andExpect(MockMvcResultMatchers.content().string("[]"));
    }

    /**
     * Method under test: {@link ReleaseController#checkRelease(Long, Long)}
     */
    @Test
    void testCheckRelease() throws Exception {
        when(releaseService.checkRelease(1L, 2L)).thenReturn(Collections.singletonList("Reason"));
        MockHttpServletRequestBuilder requestBuilder = MockMvcRequestBuilders.get("/api/release/check")
                .param("carId", "1")
                .param("driverId", "2");
        MockMvcBuilders.standaloneSetup(releaseController)
                .build()
                .perform(requestBuilder)
                .andExpect(MockMvcResultMatchers.status().isOk())
                .andExpect(MockMvcResultMatchers.content().string("[\"Reason\"]"));
    }

    /**
     * Method under test: {@link ReleaseController#getRoutes()}
     */
    @Test
    void testGetRoutes() throws Exception {
        when(releaseService.getRoutes()).thenReturn(new ArrayList<>());
        MockHttpServletRequestBuilder requestBuilder = MockMvcRequestBuilders.get("/api/release/routes");
        MockMvcBuilders.standaloneSetup(releaseController)
                .build()
                .perform(requestBuilder)
                .andExpect(MockMvcResultMatchers.status().isOk())
                .andExpect(MockMvcResultMatchers.content().string("[]"));
    }
}
