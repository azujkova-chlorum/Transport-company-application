package com.example.transportcompanyapplication.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.mockito.Mockito.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.example.transportcompanyapplication.model.WorkOrder;
import com.example.transportcompanyapplication.repository.CarRepository;
import com.example.transportcompanyapplication.repository.WorkOrderRepository;
import com.example.transportcompanyapplication.util.PatchMapper;

import java.util.Optional;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.test.context.ContextConfiguration;
import org.springframework.test.context.junit.jupiter.SpringExtension;

@ContextConfiguration(classes = {WorkOrderServiceImpl.class})
@ExtendWith(SpringExtension.class)
class WorkOrderServiceImplTest {
    @MockBean
    private WorkOrderRepository workOrderRepository;

    @MockBean
    private CarRepository carRepository;

    @MockBean
    private PatchMapper<WorkOrder> patchMapper;

    @Autowired
    private WorkOrderServiceImpl workOrderServiceImpl;

    /**
     * Method under test: {@link WorkOrderServiceImpl#changeStatus(Long, String)}
     */
    @Test
    void testChangeStatus() {
        WorkOrder workOrder = new WorkOrder();
        workOrder.setId(1L);
        workOrder.setStatus("OPEN");
        when(workOrderRepository.findById(1L)).thenReturn(Optional.of(workOrder));
        WorkOrder actualWorkOrder = workOrderServiceImpl.changeStatus(1L, "CLOSED");
        assertEquals("CLOSED", actualWorkOrder.getStatus());
        assertNotNull(actualWorkOrder.getClosedAt());
        verify(workOrderRepository).update(any());
    }
}
