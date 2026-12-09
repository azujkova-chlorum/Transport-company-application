package com.example.transportcompanyapplication.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.example.transportcompanyapplication.dto.WaybillRequest;
import com.example.transportcompanyapplication.dto.WaybillResponse;
import com.example.transportcompanyapplication.model.Waybill;
import com.example.transportcompanyapplication.repository.CarRepository;
import com.example.transportcompanyapplication.repository.DriverRepository;
import com.example.transportcompanyapplication.repository.RouteRepository;
import com.example.transportcompanyapplication.repository.WaybillRepository;
import com.example.transportcompanyapplication.service.api.ReleaseService;

import java.util.Arrays;
import java.util.Collections;
import java.util.List;

import org.junit.jupiter.api.Test;
import org.postgresql.util.PSQLException;
import org.postgresql.util.ServerErrorMessage;
import org.springframework.dao.DataIntegrityViolationException;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.test.context.ContextConfiguration;
import org.springframework.test.context.junit.jupiter.SpringExtension;

@ContextConfiguration(classes = {WaybillServiceImpl.class})
@ExtendWith(SpringExtension.class)
class WaybillServiceImplTest {
    @MockBean
    private WaybillRepository waybillRepository;

    @MockBean
    private CarRepository carRepository;

    @MockBean
    private DriverRepository driverRepository;

    @MockBean
    private RouteRepository routeRepository;

    @MockBean
    private ReleaseService releaseService;

    @Autowired
    private WaybillServiceImpl waybillServiceImpl;

    /**
     * Method under test: {@link WaybillServiceImpl#release(WaybillRequest)}
     */
    @Test
    void testReleaseDenied() {
        List<String> reasons = Collections.singletonList("Reason");
        when(releaseService.checkRelease(1L, 1L)).thenReturn(reasons);
        WaybillRequest request = new WaybillRequest();
        request.setCarId(1L);
        request.setDriverId(1L);
        request.setRouteId(1L);
        WaybillResponse actualResponse = waybillServiceImpl.release(request);
        assertFalse(actualResponse.getReleased());
        assertSame(reasons, actualResponse.getReasons());
        verify(waybillRepository, never()).saveAndFlush(any());
    }

    /**
     * Method under test: {@link WaybillServiceImpl#release(WaybillRequest)}
     */
    @Test
    void testRelease() {
        when(releaseService.checkRelease(1L, 1L)).thenReturn(Collections.emptyList());
        Waybill issued = new Waybill();
        issued.setNumber("ПЛ-20260317-043");
        when(waybillRepository.saveAndFlush(any())).thenReturn(issued);
        WaybillRequest request = new WaybillRequest();
        request.setCarId(1L);
        request.setDriverId(1L);
        request.setRouteId(1L);
        WaybillResponse actualResponse = waybillServiceImpl.release(request);
        assertTrue(actualResponse.getReleased());
        assertEquals(issued.getNumber(), actualResponse.getNumber());
        verify(waybillRepository).saveAndFlush(any());
    }

    @Test
    void returnsEveryReasonWhenInsertLosesTheReleaseRace() {
        when(releaseService.checkRelease(1L, 1L)).thenReturn(Collections.emptyList());
        ServerErrorMessage serverError = new ServerErrorMessage(
                "SERROR\0CPT409\0MВыпуск запрещен\0DТС уже на линии\nВодитель уже на линии\0");
        when(waybillRepository.saveAndFlush(any()))
                .thenThrow(new DataIntegrityViolationException("insert failed", new PSQLException(serverError)));
        WaybillRequest request = new WaybillRequest();
        request.setCarId(1L);
        request.setDriverId(1L);
        request.setRouteId(1L);

        WaybillResponse result = waybillServiceImpl.release(request);

        assertFalse(result.getReleased());
        assertEquals(Arrays.asList("ТС уже на линии", "Водитель уже на линии"), result.getReasons());
    }
}
