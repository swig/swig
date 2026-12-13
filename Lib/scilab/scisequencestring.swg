/*
 *
 * Scilab matrix of string <-> C++ std::string container
 *
 */

%include <scichar.swg>

%fragment(SWIG_AsCheck_Sequence_frag(std::string), "header") {

SWIGINTERN int
SWIG_AsCheck_Sequence_dec(std::string)(SwigSciObject obj) {
  SciErr sciErr;
  int *piAddrVar;

  sciErr = getVarAddressFromPosition(pvApiCtx, obj, &piAddrVar);
  if (sciErr.iErr) {
    printError(&sciErr, 0);
    return SWIG_ERROR;
  }

  if (isStringType(pvApiCtx, piAddrVar)) {
    return SWIG_OK;
  }
  else {
    Scierror(SCILAB_API_ARGUMENT_ERROR, _("%s: Wrong type for input argument #%d: A string is expected.\n"), SWIG_Scilab_GetFuncName(), obj);
    return SWIG_ERROR;
  }
}
}

%fragment(SWIG_AsGet_Sequence_frag(std::string), "header",
  fragment="SWIG_SciString_AsCharPtrArrayAndSize") {

SWIGINTERN int
SWIG_AsGet_Sequence_dec(std::string)(SwigSciObject obj, char ***pSequence, int *piSize, int *piAllocated) {
  int iRows = 0;
  int iCols = 0;
  if (SWIG_SciString_AsCharPtrArrayAndSize(pvApiCtx, obj, &iRows, &iCols, pSequence, piAllocated, SWIG_Scilab_GetFuncName()) != SWIG_OK) {
    return SWIG_ERROR;
  }
  if ((iRows > 1) && (iCols > 1)) {
    Scierror(SCILAB_API_ARGUMENT_ERROR, _("%s: Wrong size for input argument #%d: A string vector is expected.\n"), SWIG_Scilab_GetFuncName(), obj);
    if (*piAllocated) {
      int i;
      for (i = 0; i < iRows * iCols; i++) {
        free((*pSequence)[i]);
      }
      free(*pSequence);
    }
    *piAllocated = 0;
    return SWIG_ERROR;
  }
  *piSize = iRows * iCols;
  return SWIG_OK;
}
}

%fragment(SWIG_AsRelease_Sequence_frag(std::string), "header") {
SWIGINTERN void
SWIG_AsRelease_Sequence_dec(std::string)(char **pSequence, int iSize, int iAllocated) {
  int i;
  if (iAllocated) {
    for (i = 0; i < iSize; i++) {
      free(pSequence[i]);
    }
    free(pSequence);
  }
}
}

%fragment(SWIG_AsSize_Sequence_frag(std::string), "header",
  fragment=SWIG_AsGet_Sequence_frag(std::string),
  fragment=SWIG_AsRelease_Sequence_frag(std::string)) {

SWIGINTERN int
SWIG_AsSize_Sequence_dec(std::string)(SwigSciObject obj, int *piSize) {
  char **pSequence = NULL;
  int iAllocated = 0;
  int iRet;
  *piSize = 0;
  iRet = SWIG_AsGet_Sequence_dec(std::string)(obj, &pSequence, piSize, &iAllocated);
  SWIG_AsRelease_Sequence_dec(std::string)(pSequence, *piSize, iAllocated);
  return iRet;
}
}

%fragment(SWIG_FromCreate_Sequence_frag(std::string), "header") {

SWIGINTERN int
SWIG_FromCreate_Sequence_dec(std::string)(int size, char ***pSequence) {
  *pSequence = new char*[size]();
  return *pSequence != NULL ? SWIG_OK : SWIG_ERROR;
}
}

%fragment(SWIG_FromSet_Sequence_frag(std::string), "header",
  fragment="SWIG_SciString_FromCharPtrArrayAndSize") {

SWIGINTERN SwigSciObject
SWIG_FromSet_Sequence_dec(std::string)(int size, char **pSequence) {
  int i;
  SwigSciObject obj = SWIG_SciString_FromCharPtrArrayAndSize(pvApiCtx, SWIG_Scilab_GetOutputPosition(), 1, size, pSequence);
  for (i = 0; i < size; i++) {
    delete[] pSequence[i];
  }
  delete[] pSequence;
  return obj;
}
}

%fragment(SWIG_AsVal_SequenceItem_frag(std::string), "header") {

SWIGINTERN std::string
SWIG_AsVal_SequenceItem_dec(std::string)(SwigSciObject obj, char **pSequence, int iItemIndex) {
  return std::string(pSequence[iItemIndex]);
}
}

%fragment(SWIG_From_SequenceItem_frag(std::string), "header") {

SWIGINTERN int
SWIG_From_SequenceItem_dec(std::string)(char **pSequence, int iItemIndex, std::string itemValue) {
  char *pChar = new char[itemValue.size() + 1];
  strcpy(pChar, itemValue.c_str());
  pSequence[iItemIndex] = pChar;
  return SWIG_OK;
}
}

