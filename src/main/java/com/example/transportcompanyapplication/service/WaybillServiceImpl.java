package com.example.transportcompanyapplication.service;

import com.example.transportcompanyapplication.dto.WaybillInfo;
import com.example.transportcompanyapplication.dto.WaybillRequest;
import com.example.transportcompanyapplication.dto.WaybillResponse;
import com.example.transportcompanyapplication.exceptions.ResourceNotFoundException;
import com.example.transportcompanyapplication.model.Car;
import com.example.transportcompanyapplication.model.Driver;
import com.example.transportcompanyapplication.model.Route;
import com.example.transportcompanyapplication.model.Waybill;
import com.example.transportcompanyapplication.repository.CarRepository;
import com.example.transportcompanyapplication.repository.DriverRepository;
import com.example.transportcompanyapplication.repository.RouteRepository;
import com.example.transportcompanyapplication.repository.WaybillRepository;
import com.example.transportcompanyapplication.service.api.ReleaseService;
import com.example.transportcompanyapplication.service.api.WaybillService;
import org.postgresql.util.PSQLException;
import org.postgresql.util.ServerErrorMessage;
import org.springframework.dao.DataAccessException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;

@Service
public class WaybillServiceImpl implements WaybillService {
    private final WaybillRepository waybillRepository;
    private final CarRepository carRepository;
    private final DriverRepository driverRepository;
    private final RouteRepository routeRepository;
    private final ReleaseService releaseService;

    public WaybillServiceImpl(WaybillRepository waybillRepository, CarRepository carRepository,
                              DriverRepository driverRepository, RouteRepository routeRepository,
                              ReleaseService releaseService) {
        this.waybillRepository = waybillRepository;
        this.carRepository = carRepository;
        this.driverRepository = driverRepository;
        this.routeRepository = routeRepository;
        this.releaseService = releaseService;
    }

    @Override
    public List<WaybillInfo> getActual() {
        SimpleDateFormat format = new SimpleDateFormat("HH:mm");
        List<WaybillInfo> result = new ArrayList<>();
        for (Waybill waybill : waybillRepository.findActual()) {
            Car car = carRepository.findById(waybill.getCarId()).orElseThrow(
                    () -> new ResourceNotFoundException("Car with id = " + waybill.getCarId() + " not found!")
            );
            Driver driver = driverRepository.findById(waybill.getDriverId()).orElse(null);
            Route route = routeRepository.findById(waybill.getRouteId()).orElse(null);
            WaybillInfo info = new WaybillInfo();
            info.setId(waybill.getId());
            info.setNumber(waybill.getNumber());
            info.setIssued(format.format(waybill.getIssuedAt()));
            info.setClosed(waybill.getClosedAt() == null ? null : format.format(waybill.getClosedAt()));
            double kilometrageIn = waybill.getKilometrageIn() == null ? car.getKilometrage() : waybill.getKilometrageIn();
            info.setDistance(Math.round((kilometrageIn - waybill.getKilometrageOut()) * 10) / 10.0);
            info.setGarageNo(car.getGarageNo());
            info.setCar(car.getBrand() + " " + car.getModel());
            info.setRoute(route == null ? null : route.getNumber());
            info.setDriver(driver == null ? null : driver.getLastName() + " " + driver.getFirstName().charAt(0) + ".");
            result.add(info);
        }
        return result;
    }

    @Override
    public WaybillResponse release(WaybillRequest request) {
        WaybillResponse response = new WaybillResponse();
        List<String> reasons = releaseService.checkRelease(request.getCarId(), request.getDriverId());
        if (!reasons.isEmpty()) {
            response.setReleased(false);
            response.setReasons(reasons);
            return response;
        }
        Waybill waybill = new Waybill();
        waybill.setCarId(request.getCarId());
        waybill.setDriverId(request.getDriverId());
        waybill.setRouteId(request.getRouteId());
        try {
            Waybill issued = waybillRepository.saveAndFlush(waybill);
            response.setReleased(true);
            response.setNumber(issued.getNumber());
        } catch (DataAccessException failure) {
            List<String> conflictReasons = releaseConflictReasons(failure);
            response.setReleased(false);
            response.setReasons(conflictReasons);
        }
        return response;
    }

    private List<String> releaseConflictReasons(DataAccessException failure) {
        for (Throwable cause = failure; cause != null; cause = cause.getCause()) {
            if (cause instanceof PSQLException && "PT409".equals(((PSQLException) cause).getSQLState())) {
                ServerErrorMessage error = ((PSQLException) cause).getServerErrorMessage();
                return error != null && error.getDetail() != null
                        ? Arrays.asList(error.getDetail().split("\n"))
                        : Collections.singletonList("Выпуск на линию запрещен");
            }
        }
        throw failure;
    }

    @Override
    @Transactional
    public void close(Long id) {
        if (waybillRepository.closeOpen(id) == 0 && !waybillRepository.existsById(id)) {
            throw new ResourceNotFoundException("Waybill with id = " + id + " not found!");
        }
    }
}
