package com.example.transportcompanyapplication.service;

import com.example.transportcompanyapplication.dto.InspectionCar;
import com.example.transportcompanyapplication.dto.InspectionItem;
import com.example.transportcompanyapplication.dto.InspectionReport;
import com.example.transportcompanyapplication.dto.InspectionRequest;
import com.example.transportcompanyapplication.exceptions.ResourceNotFoundException;
import com.example.transportcompanyapplication.model.Car;
import com.example.transportcompanyapplication.model.CheckItem;
import com.example.transportcompanyapplication.model.Inspection;
import com.example.transportcompanyapplication.model.InspectionResult;
import com.example.transportcompanyapplication.model.User;
import com.example.transportcompanyapplication.repository.CarRepository;
import com.example.transportcompanyapplication.repository.CheckItemRepository;
import com.example.transportcompanyapplication.repository.InspectionRepository;
import com.example.transportcompanyapplication.repository.InspectionResultRepository;
import com.example.transportcompanyapplication.repository.UserRepository;
import com.example.transportcompanyapplication.service.api.InspectionService;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.List;

@Service
public class InspectionServiceImpl implements InspectionService {
    private final InspectionRepository inspectionRepository;
    private final InspectionResultRepository resultRepository;
    private final CheckItemRepository checkItemRepository;
    private final CarRepository carRepository;
    private final UserRepository userRepository;

    public InspectionServiceImpl(InspectionRepository inspectionRepository, InspectionResultRepository resultRepository,
                                 CheckItemRepository checkItemRepository, CarRepository carRepository,
                                 UserRepository userRepository) {
        this.inspectionRepository = inspectionRepository;
        this.resultRepository = resultRepository;
        this.checkItemRepository = checkItemRepository;
        this.carRepository = carRepository;
        this.userRepository = userRepository;
    }

    @Override
    public List<CheckItem> getCheckItems() {
        return checkItemRepository.findAll(Sort.by("id"));
    }

    @Override
    public List<InspectionCar> getCars() {
        List<InspectionCar> result = new ArrayList<>();
        for (Car car : carRepository.findAll(Sort.by("id"))) {
            InspectionCar item = new InspectionCar();
            item.setId(car.getId());
            item.setGarageNo(car.getGarageNo());
            item.setBrand(car.getBrand());
            item.setModel(car.getModel());
            item.setLicensePlate(car.getLicensePlate());
            item.setStatus(car.getStatus());
            Inspection inspection = inspectionRepository.findTodayPreTrip(car.getId());
            item.setTodayResult(inspection == null ? null : inspection.getPassed());
            result.add(item);
        }
        return result;
    }

    @Override
    @Transactional
    public InspectionReport inspect(InspectionRequest request, String inspectorLogin) {
        carRepository.findById(request.getCarId()).orElseThrow(
                () -> new ResourceNotFoundException("Car with id = " + request.getCarId() + " not found!")
        );
        User inspector = userRepository.findByLogin(inspectorLogin).orElse(null);
        Inspection inspection = new Inspection();
        inspection.setCarId(request.getCarId());
        inspection.setInspectorId(inspector == null ? null : inspector.getId().longValue());
        inspection.setKind(request.getKind() == null ? "PRE" : request.getKind());
        inspection = inspectionRepository.saveAndFlush(inspection);
        for (InspectionItem item : request.getResults()) {
            InspectionResult result = new InspectionResult();
            result.setInspectionId(inspection.getId());
            result.setCheckItemId(item.getCheckItemId());
            result.setOk(item.getOk());
            result.setComment(item.getComment() == null || item.getComment().trim().isEmpty() ? null : item.getComment());
            resultRepository.saveAndFlush(result);
        }
        InspectionReport report = new InspectionReport();
        report.setId(inspection.getId());
        report.setPassed(inspectionRepository.finalizeInspection(inspection.getId()));
        report.setDefects(inspectionRepository.getDefects(inspection.getId()));
        return report;
    }
}
