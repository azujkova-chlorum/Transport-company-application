package com.example.transportcompanyapplication.controller;

import static org.mockito.Mockito.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.example.transportcompanyapplication.dto.WaybillRequest;
import com.example.transportcompanyapplication.dto.WaybillResponse;
import com.example.transportcompanyapplication.service.api.WaybillService;
import com.fasterxml.jackson.databind.ObjectMapper;

import java.util.ArrayList;
import java.util.Collections;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.MediaType;
import org.springframework.test.context.ContextConfiguration;
import org.springframework.test.context.junit.jupiter.SpringExtension;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.MockMvcRequestBuilders;
import org.springframework.test.web.servlet.result.MockMvcResultMatchers;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

@ContextConfiguration(classes = {WaybillController.class})
@ExtendWith(SpringExtension.class)
class WaybillControllerTest {
    @Autowired
    private WaybillController waybillController;

    @MockBean
    private WaybillService waybillService;

    /**
     * Method under test: {@link WaybillController#getActual()}
     */
    @Test
    void testGetActual() throws Exception {
        when(waybillService.getActual()).thenReturn(new ArrayList<>());
        MockHttpServletRequestBuilder requestBuilder = MockMvcRequestBuilders.get("/api/waybills");
        MockMvcBuilders.standaloneSetup(waybillController)
                .build()
                .perform(requestBuilder)
                .andExpect(MockMvcResultMatchers.status().isOk())
                .andExpect(MockMvcResultMatchers.content().string("[]"));
    }

    /**
     * Method under test: {@link WaybillController#release(WaybillRequest)}
     */
    @Test
    void testRelease() throws Exception {
        WaybillResponse response = new WaybillResponse();
        response.setReleased(true);
        response.setNumber("ПЛ-1");
        when(waybillService.release((WaybillRequest) any())).thenReturn(response);

        WaybillRequest request = new WaybillRequest();
        request.setCarId(1L);
        request.setDriverId(1L);
        request.setRouteId(1L);
        String content = (new ObjectMapper()).writeValueAsString(request);
        MockHttpServletRequestBuilder requestBuilder = MockMvcRequestBuilders.post("/api/waybills")
                .contentType(MediaType.APPLICATION_JSON)
                .content(content);
        MockMvcBuilders.standaloneSetup(waybillController)
                .build()
                .perform(requestBuilder)
                .andExpect(MockMvcResultMatchers.status().isCreated());
    }

    /**
     * Method under test: {@link WaybillController#release(WaybillRequest)}
     */
    @Test
    void testReleaseDenied() throws Exception {
        WaybillResponse response = new WaybillResponse();
        response.setReleased(false);
        response.setReasons(Collections.singletonList("Reason"));
        when(waybillService.release((WaybillRequest) any())).thenReturn(response);

        String content = (new ObjectMapper()).writeValueAsString(new WaybillRequest());
        MockHttpServletRequestBuilder requestBuilder = MockMvcRequestBuilders.post("/api/waybills")
                .contentType(MediaType.APPLICATION_JSON)
                .content(content);
        MockMvcBuilders.standaloneSetup(waybillController)
                .build()
                .perform(requestBuilder)
                .andExpect(MockMvcResultMatchers.status().isConflict());
    }

    /**
     * Method under test: {@link WaybillController#close(Long)}
     */
    @Test
    void testClose() throws Exception {
        MockHttpServletRequestBuilder requestBuilder = MockMvcRequestBuilders.patch("/api/waybills/close/{id}", 1L);
        MockMvcBuilders.standaloneSetup(waybillController)
                .build()
                .perform(requestBuilder)
                .andExpect(MockMvcResultMatchers.status().isOk());
        verify(waybillService).close(1L);
    }
}
