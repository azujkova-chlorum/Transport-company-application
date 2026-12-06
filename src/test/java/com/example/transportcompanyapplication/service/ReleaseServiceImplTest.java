package com.example.transportcompanyapplication.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.example.transportcompanyapplication.repository.CarRepository;
import com.example.transportcompanyapplication.repository.InspectionRepository;
import com.example.transportcompanyapplication.repository.MedicalCheckRepository;
import com.example.transportcompanyapplication.repository.RouteRepository;
import com.example.transportcompanyapplication.repository.WaybillRepository;
import com.example.transportcompanyapplication.repository.WorkOrderRepository;

import java.util.ArrayList;
import java.util.List;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.test.context.ContextConfiguration;
import org.springframework.test.context.junit.jupiter.SpringExtension;

@ContextConfiguration(classes = {ReleaseServiceImpl.class})
@ExtendWith(SpringExtension.class)
class ReleaseServiceImplTest {
    @MockBean
    private CarRepository carRepository;

    @MockBean
    private InspectionRepository inspectionRepository;

    @MockBean
    private MedicalCheckRepository medicalCheckRepository;

    @MockBean
    private WorkOrderRepository workOrderRepository;

    @MockBean
    private WaybillRepository waybillRepository;

    @MockBean
    private RouteRepository routeRepository;

    @Autowired
    private ReleaseServiceImpl releaseServiceImpl;

    /**
     * Method under test: {@link ReleaseServiceImpl#checkRelease(Long, Long)}
     */
    @Test
    void testCheckRelease() {
        ArrayList<String> reasons = new ArrayList<>();
        when(waybillRepository.checkRelease(1L, 2L)).thenReturn(reasons);
        List<String> actualReasons = releaseServiceImpl.checkRelease(1L, 2L);
        assertSame(reasons, actualReasons);
        verify(waybillRepository).checkRelease(1L, 2L);
    }

    /**
     * Method under test: {@link ReleaseServiceImpl#checkRelease(Long, Long)}
     */
    @Test
    void testCheckReleaseWithoutDriver() {
        List<String> actualReasons = releaseServiceImpl.checkRelease(1L, null);
        assertEquals(1, actualReasons.size());
        assertEquals("Не назначен водитель", actualReasons.get(0));
    }
}
