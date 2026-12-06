package com.example.transportcompanyapplication.controller;

import static org.mockito.Mockito.any;
import static org.mockito.Mockito.when;

import com.example.transportcompanyapplication.dto.WorkOrderRequest;
import com.example.transportcompanyapplication.dto.WorkOrderStatusRequest;
import com.example.transportcompanyapplication.model.WorkOrder;
import com.example.transportcompanyapplication.service.api.WorkOrderService;
import com.fasterxml.jackson.databind.ObjectMapper;

import java.util.ArrayList;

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

@ContextConfiguration(classes = {WorkOrderController.class})
@ExtendWith(SpringExtension.class)
class WorkOrderControllerTest {
    @Autowired
    private WorkOrderController workOrderController;

    @MockBean
    private WorkOrderService workOrderService;

    /**
     * Method under test: {@link WorkOrderController#getActual()}
     */
    @Test
    void testGetActual() throws Exception {
        when(workOrderService.getActual()).thenReturn(new ArrayList<>());
        MockHttpServletRequestBuilder requestBuilder = MockMvcRequestBuilders.get("/api/work-orders");
        MockMvcBuilders.standaloneSetup(workOrderController)
                .build()
                .perform(requestBuilder)
                .andExpect(MockMvcResultMatchers.status().isOk())
                .andExpect(MockMvcResultMatchers.content().string("[]"));
    }

    /**
     * Method under test: {@link WorkOrderController#create(WorkOrderRequest)}
     */
    @Test
    void testCreate() throws Exception {
        WorkOrder workOrder = new WorkOrder();
        workOrder.setId(1L);
        when(workOrderService.create((WorkOrderRequest) any())).thenReturn(workOrder);

        WorkOrderRequest request = new WorkOrderRequest();
        request.setCarId(1L);
        request.setDescription("Description");
        String content = (new ObjectMapper()).writeValueAsString(request);
        MockHttpServletRequestBuilder requestBuilder = MockMvcRequestBuilders.post("/api/work-orders")
                .contentType(MediaType.APPLICATION_JSON)
                .content(content);
        MockMvcBuilders.standaloneSetup(workOrderController)
                .build()
                .perform(requestBuilder)
                .andExpect(MockMvcResultMatchers.status().isCreated());
    }

    /**
     * Method under test: {@link WorkOrderController#changeStatus(Long, WorkOrderStatusRequest)}
     */
    @Test
    void testChangeStatus() throws Exception {
        WorkOrder workOrder = new WorkOrder();
        workOrder.setId(1L);
        workOrder.setStatus("CLOSED");
        when(workOrderService.changeStatus(1L, "CLOSED")).thenReturn(workOrder);

        WorkOrderStatusRequest request = new WorkOrderStatusRequest();
        request.setStatus("CLOSED");
        String content = (new ObjectMapper()).writeValueAsString(request);
        MockHttpServletRequestBuilder requestBuilder = MockMvcRequestBuilders.patch("/api/work-orders/{id}", 1L)
                .contentType(MediaType.APPLICATION_JSON)
                .content(content);
        MockMvcBuilders.standaloneSetup(workOrderController)
                .build()
                .perform(requestBuilder)
                .andExpect(MockMvcResultMatchers.status().isOk());
    }
}
